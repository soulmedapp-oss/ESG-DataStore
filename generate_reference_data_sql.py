"""Generate a PostgreSQL master-data snapshot from the project's source files."""

import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(os.getenv('ESG_BACKEND_ROOT', r'D:\Biru\backend\backend_v2\esg-backend-main\esg-backend-main'))
sys.path.insert(0, str(ROOT / 'src'))
from constants.index import country_list, country_list_with_states


def literal(value):
    return "'" + str(value).replace("'", "''") + "'"


def generate():
    industries = json.loads((ROOT / 'src/assets/industry_emission_targets.json').read_text(encoding='utf-8'))['industry_emission_targets']
    states = country_list_with_states()
    lines = [
        '-- Snapshot of the application\'s current master data. Review before production use.',
        '-- Reruns add missing records only; existing values are not updated or deleted.',
        '-- Snapshot of the application reference tables.',
        'BEGIN;',
        "DO $$ DECLARE pair text[]; BEGIN FOREACH pair SLICE 1 IN ARRAY ARRAY[['master_countries','countries'],['master_states','states'],['master_industries','industries'],['master_sub_industries','sub_industries']] LOOP IF to_regclass(format('%I.%I', current_schema(), pair[1])) IS NOT NULL THEN IF to_regclass(format('%I.%I', current_schema(), pair[2])) IS NOT NULL THEN RAISE EXCEPTION 'Both % and % exist in schema %; resolve this before continuing', pair[1], pair[2], current_schema(); END IF; EXECUTE format('ALTER TABLE %I.%I RENAME TO %I', current_schema(), pair[1], pair[2]); END IF; END LOOP; END $$;",
        'CREATE TABLE IF NOT EXISTS countries (name text PRIMARY KEY, is_active boolean NOT NULL DEFAULT true);',
        'CREATE TABLE IF NOT EXISTS states (country_name text NOT NULL REFERENCES countries(name), name text NOT NULL, display_order integer NOT NULL, is_active boolean NOT NULL DEFAULT true, PRIMARY KEY (country_name, name));',
        'CREATE TABLE IF NOT EXISTS industries (id integer PRIMARY KEY, name text NOT NULL UNIQUE, is_active boolean NOT NULL DEFAULT true);',
        'CREATE TABLE IF NOT EXISTS sub_industries (industry_id integer NOT NULL REFERENCES industries(id), name text NOT NULL, display_order integer NOT NULL, emission_targets jsonb NOT NULL, is_active boolean NOT NULL DEFAULT true, PRIMARY KEY (industry_id, name));',
        '-- Add the flag to tables created by the previous script; preserve existing values on reruns.',
        'ALTER TABLE countries ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;',
        'ALTER TABLE states ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;',
        'ALTER TABLE industries ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;',
        'ALTER TABLE sub_industries ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;',
    ]
    for name in country_list:
        lines.append(f'INSERT INTO countries (name) VALUES ({literal(name)}) ON CONFLICT (name) DO NOTHING;')
    for country in country_list:
        seen = set()
        for group in states[country]:
            for state in group.get('options', []):
                if state in seen:
                    continue
                seen.add(state)
                lines.append(f'INSERT INTO states (country_name, name, display_order) VALUES ({literal(country)}, {literal(state)}, {len(seen)}) ON CONFLICT (country_name, name) DO NOTHING;')
    for industry in industries:
        industry_id = int(industry['industry_id'])
        lines.append(f"INSERT INTO industries (id, name) VALUES ({industry_id}, {literal(industry['industry_type'])}) ON CONFLICT (id) DO NOTHING;")
        for position, sub in enumerate(industry.get('sub_industries', []), 1):
            targets = {key: value for key, value in sub.items() if key != 'name'}
            payload = json.dumps(targets, ensure_ascii=False, separators=(',', ':'))
            lines.append(f"INSERT INTO sub_industries (industry_id, name, display_order, emission_targets) VALUES ({industry_id}, {literal(sub['name'])}, {position}, {literal(payload)}::jsonb) ON CONFLICT (industry_id, name) DO NOTHING;")
    lines.extend(['COMMIT;', ''])
    return '\n'.join(lines)


SEED_ADMIN = "nullif(current_setting('app.geography_seed_admin_id', true), '')::uuid"
SEED_ADMIN_CHECK = f"""DO $$
DECLARE
    seed_admin uuid := {SEED_ADMIN};
    candidates uuid[];
BEGIN
    IF seed_admin IS NULL THEN
        SELECT array_agg(id) INTO candidates FROM users
        WHERE lower(email) = 'sysadmin@cleaffo.com'
            AND username IN ('sysadmin', 'sysadmi') AND (role = 'ADMIN' OR is_admin);
        IF coalesce(cardinality(candidates), 0) = 1 THEN
            seed_admin := candidates[1];
        END IF;
    END IF;
    IF seed_admin IS NULL OR NOT EXISTS (
        SELECT 1 FROM users WHERE id = seed_admin AND (role = 'ADMIN' OR is_admin)
    ) THEN
        RAISE EXCEPTION 'Provision the default seed admin or set app.geography_seed_admin_id to a system administrator UUID';
    END IF;
    PERFORM set_config('app.geography_seed_admin_id', seed_admin::text, true);
END $$;"""


def geography_seed_lines(lines):
    result = []
    for line in lines:
        if not line.startswith('INSERT INTO '):
            continue
        insert, conflict = line.rsplit(') ON CONFLICT', 1)
        columns, values = insert.split(') VALUES (', 1)
        if columns.startswith('INSERT INTO states '):
            country, state_values = re.fullmatch(r"('(?:[^']|'')*'), (.+)", values).groups()
            columns = columns.replace('country_name', 'country_id')
            values = f'(SELECT id FROM countries WHERE name = {country}), {state_values}'
            conflict = conflict.replace('(country_name, name)', '(country_id, name)', 1)
        result.append(
            f'{columns}, inserted_at, inserted_by, modified_at, modified_by) VALUES '
            f'({values}, now(), {SEED_ADMIN}, now(), {SEED_ADMIN}) ON CONFLICT{conflict}'
        )
    return result




def reset_seed_script(table, lines, child=None):
    ddl = next(line for line in lines if line.startswith('CREATE TABLE'))
    ddl = ddl.replace('CREATE TABLE IF NOT EXISTS', 'CREATE TABLE')
    audit_columns = (
        'inserted_at timestamptz, inserted_by uuid, '
        'modified_at timestamptz, modified_by uuid'
    )
    ddl = ddl.replace(' (', f' ({audit_columns}, ', 1)
    drops = [f'DROP TABLE IF EXISTS {child};'] if child else []
    drops.append(f'DROP TABLE IF EXISTS {table};')
    inserts = [line for line in lines if line.startswith('INSERT INTO ')]
    audit = (
        f'UPDATE {table} SET inserted_at = now(), modified_at = now(), '
        f'inserted_by = {SEED_ADMIN}, modified_by = {SEED_ADMIN};'
    )
    return '\n'.join([
        f'-- Reset and seed {table}. This removes existing rows and audit history.',
        *([f'-- Also drops {child}; run its seed script next.'] if child else []),
        'BEGIN;', SEED_ADMIN_CHECK, *drops, ddl, *inserts, audit, 'COMMIT;', '',
    ])




def split_scripts():
    tables = ('countries', 'states', 'industries', 'sub_industries')
    groups = {name: [] for name in tables}
    for line in generate().splitlines():
        match = re.match(r'^(?:CREATE TABLE IF NOT EXISTS|ALTER TABLE|INSERT INTO) (\w+)', line)
        if match and match.group(1) in groups:
            groups[match.group(1)].append(line)
    result = {}
    for position, name in enumerate(tables, 1):
        if name in ('countries', 'states'):
            header = [
                f'-- {name}: run after 00_geography_schema.sql.',
                '-- Uses the default seed admin or the app.geography_seed_admin_id session setting.',
                '-- Adds missing rows only; existing values and audit history remain unchanged.',
                'BEGIN;', SEED_ADMIN_CHECK,
            ]
            result[f'{position:02d}_{name}.sql'] = '\n'.join(
                header + geography_seed_lines(groups[name]) + ['COMMIT;', '']
            )
            continue

        child = 'sub_industries' if name == 'industries' else None
        result[f'{position:02d}_{name}.sql'] = reset_seed_script(name, groups[name], child)
    return result


if __name__ == '__main__':
    for filename, content in split_scripts().items():
        output = Path(__file__).resolve().parent / filename
        output.write_text(content, encoding='utf-8', newline='\n')
        print(f'Wrote {output}')
