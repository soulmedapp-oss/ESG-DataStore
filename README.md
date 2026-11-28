# ESG staging database setup

These PostgreSQL scripts are a reviewed-from-source staging bootstrap candidate. Test with disposable data and obtain business approval of questions, lookup values and emission targets before production use. They do not create a database or configure the database server, credentials, SSL, backups or authorization policies.

## Fresh staging setup

Connect to the **new, empty staging database** in pgAdmin Query Tool (or Supabase SQL Editor). First verify the database name and schema:

```sql
SELECT current_database(), current_schema();
```

Run each file in the following order and confirm success before continuing:

1. `00_application_schema.sql` — creates the application tables, types and indexes, including commute invitations. It creates `alembic_version` and records the already-included `001_commute_invitations` revision. **Run only in a new, empty application schema.** It refuses existing application tables; do not use it to upgrade an existing database and do not run the commute invitation migration separately.
2. `01_countries.sql`
3. `02_states.sql`
4. `03_industries.sql`
5. `04_sub_industries.sql`
6. `05_lookup_categories.sql`
7. `06_lookup_values.sql`
8. `07_initial_questions.sql` — inserts the initial 407 question definitions and records seed batch `initial_questions_v1`. A rerun with that marker is a no-op; if questions already exist without the marker, the script refuses to run. It does not update old questions.
9. `08_verify_bootstrap.sql` — read-only counts and migration/seed markers.

Expected initial counts: countries 196, states 1,612, industries 11, sub_industries 74, lookup_categories 15, lookup_values 1,508, questions 407. These are snapshot counts, not business approval. State options are absent for 125 countries. No administrator user or emission-factor rows are created; do not use the hard-coded admin seeder. Company/customer records start empty.

Each write script has its own transaction: if one fails, execute `ROLLBACK` in the same SQL session before investigating. Earlier completed scripts are not undone. The `00` baseline is deliberately not repeatable and protects existing application tables and types. Reference scripts use unique keys and `ON CONFLICT DO NOTHING`: reruns add missing rows but never update or reactivate existing ones. If old `master_` and new names both exist, the reference script refuses to choose between them.

Each reference table has an `is_active` boolean, defaulting to true. Country, state, industry, sub-industry and live lookup endpoints use active data. Some options in question definitions and carbon-plan target calculations remain file-based and require separate migration/versioning work.

## Regenerating snapshots

Use the V2 backend's Python environment with SQLAlchemy installed, and run:

```powershell
cd D:\Biru\DatabaseScripts
python generate_application_bootstrap.py
python generate_reference_data_sql.py
python generate_lookup_sql.py
```

The generators read the current V2 backend at `D:\Biru\backend\backend_v2\esg-backend-main\esg-backend-main`. Set `ESG_BACKEND_ROOT` if it moves. Regeneration is for development: review the diffs and create a new migration for changes to an existing database. Never replace a production baseline and rerun it against live tables.

The Alembic migration files remain in the backend repository. SQL-managed reference tables and `seed_history` are excluded from Alembic autogeneration by the backend's filter; apply updates to them via reviewed scripts. The baseline tracks only the existing invitation revision, not future revisions.

### Assigning a system administrator

`09_assign_system_admin.sql` assigns the existing `ADMIN` role to exactly one user, identified by email. Replace the placeholder with the dedicated administrator account's email before executing it in pgAdmin's Query Tool against the intended database. The script fails if the address is missing or does not identify exactly one user, and rerunning it does not create a duplicate. The user must sign in again after promotion. `ADMIN` is a system-wide role and is distinct from company roles: converting an ordinary company user changes their normal login and access, so use a dedicated account. To revoke, an authorized operator must explicitly assign the account's appropriate previous role; do not guess or mass-update users.

### Independent system-admin permission

For an existing deployment, run `10_add_system_admin_permission.sql` before deploying the backend that expects the new column. Run the corresponding Alembic migration (`002_user_system_admin`) as part of the normal migration process; it tolerates the column already existing. New permissions default to false. To grant access, edit the placeholder in `11_grant_system_admin_permission.sql`, then run it against the intended database. This leaves the user's company role unchanged and is safe to repeat. To revoke, update `is_admin` to false for the intended user. Existing `ADMIN` role accounts remain administrators independently of this flag; change their role only with an explicit account migration plan. Script `09_assign_system_admin.sql` is the older dedicated-account role approach and should not be used to grant admin access to a company user.
