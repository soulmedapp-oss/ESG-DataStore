"""Validate bootstrap scripts in a throwaway schema inside a rolled-back transaction."""
from pathlib import Path
from uuid import uuid4
import bcrypt
import psycopg2
from psycopg2 import sql
from dotenv import dotenv_values

root = Path(r'D:\Biru\backend\backend_v2\esg-backend-main\esg-backend-main')
env = dotenv_values(root / '.env')
if env.get('DB_HOST') not in ('localhost', '127.0.0.1', '::1') or env.get('DB_NAME') != 'esg_local':
    raise SystemExit('Refusing to test outside local esg_local')

def body(path):
    lines = path.read_text(encoding='utf-8-sig').splitlines()
    assert 'BEGIN;' in lines and 'COMMIT;' in lines
    return '\n'.join(line for line in lines if line not in ('BEGIN;', 'COMMIT;'))

own = Path(__file__).resolve().parent
data = own
files = [own / '00_application_schema.sql'] + [data / name for name in (
    '01_countries.sql', '02_states.sql', '03_industries.sql', '04_sub_industries.sql',
    '05_lookup_categories.sql', '06_lookup_values.sql')] + [own / '07_initial_questions.sql']
connection = psycopg2.connect(host=env['DB_HOST'], port=env['DB_PORT'], dbname=env['DB_NAME'], user=env['DB_USER'], password=env['DB_PASSWORD'])
try:
    with connection.cursor() as cursor:
        schema = 'bootstrap_test_' + uuid4().hex
        cursor.execute(sql.SQL('CREATE SCHEMA {}').format(sql.Identifier(schema)))
        cursor.execute(sql.SQL('SET LOCAL search_path TO {}, pg_catalog').format(sql.Identifier(schema)))
        cursor.execute(body(files[0]))
        cursor.execute(body(own / '10_add_system_admin_permission.sql'))
        password = uuid4().hex.encode()
        password_hash = bcrypt.hashpw(password, bcrypt.gensalt(rounds=10)).decode()
        for key, value in (
            ('username', 'bootstrap_test'),
            ('email', 'bootstrap@example.test'),
            ('password_hash', password_hash),
        ):
            cursor.execute("SELECT set_config(%s, %s, true)", ('app.geography_admin_' + key, value))
        cursor.execute(body(own / '00_geography_seed_admin.sql'))
        cursor.execute(body(own / '00_geography_seed_admin.sql'))
        cursor.execute("SELECT current_setting('app.geography_seed_admin_id')::uuid")
        admin_id = cursor.fetchone()[0]
        cursor.execute("SELECT role, is_admin, email_verified FROM users WHERE id=%s", (admin_id,))
        assert cursor.fetchone() == ('ADMIN', True, False)
        cursor.execute(body(own / '00_geography_schema.sql'))
        cursor.execute(body(own / '00_geography_schema.sql'))
        for file in files[1:]:
            cursor.execute(body(file))
        for file in files[1:3]:
            cursor.execute(body(file))
        for table in ('countries', 'states'):
            cursor.execute(sql.SQL(
                'SELECT count(*) FROM {} WHERE inserted_by = %s AND modified_by = %s '
                'AND inserted_at IS NOT NULL AND inserted_at = modified_at'
            ).format(sql.Identifier(table)), (admin_id, admin_id))
            audited_count = cursor.fetchone()[0]
            assert audited_count == (196 if table == 'countries' else 1612)
        cursor.execute(body(files[-1]))
        for table, expected in [('questions', 407), ('countries', 196), ('states', 1612),
                                ('industries', 11), ('sub_industries', 74),
                                ('lookup_categories', 15), ('lookup_values', 1508)]:
            cursor.execute(sql.SQL('SELECT count(*) FROM {}').format(sql.Identifier(table)))
            count = cursor.fetchone()[0]
            assert count == expected, (table, count, expected)
            print(table, count)
        cursor.execute('SELECT version_num FROM alembic_version')
        assert cursor.fetchone()[0] == '001_commute_invitations'
        cursor.execute((own / '08_verify_bootstrap.sql').read_text(encoding='utf-8'))
        assert cursor.fetchone()[0] == 'initial_questions_v1'
        cursor.execute('SAVEPOINT rerun_baseline')
        try:
            cursor.execute(body(files[0]))
        except psycopg2.errors.RaiseException:
            cursor.execute('ROLLBACK TO SAVEPOINT rerun_baseline')
            print('Baseline correctly refuses existing application tables')
        else:
            raise AssertionError('Existing schema must be refused')
        cursor.execute('DELETE FROM seed_history')
        cursor.execute('SAVEPOINT preexisting_questions')
        try:
            cursor.execute(body(files[-1]))
        except psycopg2.errors.RaiseException:
            cursor.execute('ROLLBACK TO SAVEPOINT preexisting_questions')
            print('Question seed correctly refuses untracked existing questions')
        else:
            raise AssertionError('Preexisting questions must be refused')
finally:
    connection.rollback()
    connection.close()
