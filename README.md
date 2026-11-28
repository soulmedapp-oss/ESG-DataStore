# ESG database reference scripts

Run the PostgreSQL scripts in this order in pgAdmin Query Tool against the intended database:

1. `01_countries.sql`
2. `02_states.sql` (requires countries)
3. `03_industries.sql`
4. `04_sub_industries.sql` (requires industries)
5. `05_lookup_categories.sql`
6. `06_lookup_values.sql` (requires lookup categories)

Each script uses its own transaction. If one fails, roll it back and fix the error before continuing. Previously successful scripts are not automatically undone. Review existing table definitions and constraints before running against an established database. If both an old `master_` name and the new name exist, the affected script stops for review.

Each table has `is_active` defaulting to `true`. Repeating a script inserts missing records only; it does not create duplicates, overwrite data, or reactivate rows. Existing values need a separately reviewed update script. For example:

```sql
UPDATE countries SET is_active = false WHERE name = 'India';
```

The current backend country, state, industry and sub-industry dropdowns read these tables and filter active rows. The parent and child flags are checked separately. Some question definitions and carbon-plan calculations still read source-file data and have not yet moved to database tables.

The snapshot has 196 countries, 1,612 distinct states, 11 industries, 74 sub-industries, 15 lookup categories and 1,508 distinct lookup values. State options are missing for 125 countries. Review the data before production. These scripts do not create the rest of the application schema or seed questions/emission factors.

After source-data changes, regenerate all four scripts:

```powershell
cd D:\Biru\DatabaseScripts
python generate_reference_data_sql.py
python generate_lookup_sql.py
```

The generator uses the V2 backend at `D:\Biru\backend\backend_v2\esg-backend-main\esg-backend-main`; set `ESG_BACKEND_ROOT` if it moves. Alembic migration files remain in the backend project.
