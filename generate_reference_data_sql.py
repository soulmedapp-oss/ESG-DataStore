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


def split_scripts():
    tables = ('countries', 'states', 'industries', 'sub_industries')
    groups = {name: [] for name in tables}
    for line in generate().splitlines():
        match = re.match(r'^(?:CREATE TABLE IF NOT EXISTS|ALTER TABLE|INSERT INTO) (\w+)', line)
        if match and match.group(1) in groups:
            groups[match.group(1)].append(line)
    result = {}
    for position, name in enumerate(tables, 1):
        old = 'master_' + name
        rename = (
            "DO $$ BEGIN "
            f"IF to_regclass(format('%I.%I', current_schema(), '{old}')) IS NOT NULL THEN "
            f"IF to_regclass(format('%I.%I', current_schema(), '{name}')) IS NOT NULL THEN "
            f"RAISE EXCEPTION 'Both {old} and {name} exist; resolve before continuing'; END IF; "
            f"EXECUTE format('ALTER TABLE %I.%I RENAME TO %I', current_schema(), '{old}', '{name}'); "
            'END IF; END $$;'
        )
        header = [f'-- {name}: run scripts in numerical order.',
                  '-- Adds missing rows only; existing values and active flags remain unchanged.',
                  'BEGIN;', rename]
        result[f'{position:02d}_{name}.sql'] = '\n'.join(header + groups[name] + ['COMMIT;', ''])
    return result


if __name__ == '__main__':
    for filename, content in split_scripts().items():
        output = Path(__file__).resolve().parent / filename
        output.write_text(content, encoding='utf-8', newline='\n')
        print(f'Wrote {output}')
