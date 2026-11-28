# ESG database scripts

`01_create_and_seed_reference_data.sql` creates and loads PostgreSQL master tables for countries, states/provinces, industries and sub-industries. Run it from pgAdmin Query Tool after checking that you have selected the intended database. The script uses a transaction; on an error before `COMMIT`, execute `ROLLBACK` before retrying.

The tables use a non-null boolean `is_active` column with default `true`. Earlier master_-prefixed tables are renamed without deleting their rows. If both old and new names exist for any table, the script stops and rolls back so the conflict can be reviewed. Existing tables get the column if it is missing. Inserts use unique keys and `ON CONFLICT DO NOTHING`: reruns add missing records without duplicates, updating existing values, or reactivating records. Check existing tables and constraints before running this script on an established database.

Example: deactivate a country (replace the name with the required value):

```sql
UPDATE countries SET is_active = false WHERE name = 'India';
```

Use `true` to reactivate. Each table has its own flag; setting a country or industry inactive does not change its child rows. When the application is updated to read these tables, the queries must explicitly filter for active records, including their parent where appropriate. The current app still reads from source files, so these flags do not change dropdowns yet.

The snapshot contains 196 countries, 1,612 distinct states/provinces, 11 industries, and 74 sub-industries. The source has no states for 125 countries and requires review before production. This script does not create application tables, questions, or emission-factor records.

To regenerate the snapshot after changing backend data, run:

```powershell
cd D:\Biru\DatabaseScripts
python generate_reference_data_sql.py
```

The generator reads the current V2 backend at `D:\Biru\backend\backend_v2\esg-backend-main\esg-backend-main`. Set `ESG_BACKEND_ROOT` if that project moves. Existing rows are not updated by reruns; changes require a separately reviewed update script. Alembic migrations remain in the backend project because the migration tool needs them there.
