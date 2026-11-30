# ESG staging database setup

These PostgreSQL scripts are a reviewed-from-source staging bootstrap candidate. Test with disposable data and obtain business approval of questions, lookup values and emission targets before production use. They do not create a database or configure the database server, credentials, SSL, backups or authorization policies.

## Fresh staging setup

Connect to the **new, empty staging database** in pgAdmin Query Tool (or Supabase SQL Editor). First verify the database name and schema:

```sql
SELECT current_database(), current_schema();
```

Run each file in the following order and confirm success before continuing:

1. `00_application_schema.sql` — creates the application tables, types and indexes, including commute invitations. It creates `alembic_version` and records the already-included `001_commute_invitations` revision. **Run only in a new, empty application schema.** It refuses existing application tables; do not use it to upgrade an existing database and do not run the commute invitation migration separately.
2. Run `10_add_system_admin_permission.sql`. Run `00_geography_seed_admin.sql` in the seed SQL session. The template defaults to username `sysadmi` and email `sysadmin@cleaffo.com`, with a bcrypt hash whose randomly generated password was discarded. To supply your own account details for portal access, set the following values before running the script:
   - `app.geography_admin_username` for the dedicated account username.
   - `app.geography_admin_email` for the administrator's controlled mailbox.
   - `app.geography_admin_password_hash` for a bcrypt hash of a unique password, with cost 10–15. Use a parameterized database client to set this value and keep it out of source control.

   For example, set the username with `SET app.geography_admin_username = 'your-admin-username';`. The provisioning script creates the system admin, or reuses the matching system admin on rerun. It sets `app.geography_seed_admin_id` in that same session. On first sign-in, the new administrator must verify the configured email address.

   Run `00_geography_schema.sql`, then `01_countries.sql` in that session. Both seed files use the selected admin ID and PostgreSQL transaction timestamps for the audit fields.
3. `02_states.sql`
4. `03_industries.sql`
5. `04_sub_industries.sql`
6. `05_lookup_categories.sql`
7. `06_lookup_values.sql`
8. `07_initial_questions.sql` — inserts the initial 407 question definitions and records seed batch `initial_questions_v1`. A rerun with that marker is a no-op; if questions already exist without the marker, the script refuses to run. It does not update old questions.
9. `08_verify_bootstrap.sql` — read-only counts and migration/seed markers.

Expected initial counts: countries 196, states 1,612, industries 11, sub_industries 74, lookup_categories 15, lookup_values 1,508, questions 407. These are snapshot counts, not business approval. State options are absent for 125 countries. The setup provisions one seed administrator and creates no emission-factor rows. Company/customer records start empty.

Each write script has its own transaction: if one fails, execute `ROLLBACK` in the same SQL session before investigating. Earlier completed scripts are not undone. The `00` baseline is deliberately not repeatable and protects existing application tables and types. Country and state insert scripts preserve existing rows. Scripts `03_industries.sql` through `06_lookup_values.sql` intentionally reset and reseed their tables. They delete custom rows and audit history. Run `03` immediately followed by `04`, and `05` immediately followed by `06`, because each parent reset drops its child table. All six seeds require a verified administrator. The default seed account is resolved by username and email in any SQL session. For a different seed account, set app.geography_seed_admin_id to its UUID in the session running the seeds.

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

### Country and state administration

For existing country and state tables without the audit fields or cascading key, run `12_geography_admin.sql` after the application, country, and state tables exist. Apply it before releasing the backend and frontend geography admin changes. The script can be rerun and uses a transaction. It adds nullable audit fields and makes the state-to-country foreign key cascade country name changes while protecting countries referenced by states from deletion. Existing rows keep blank audit history. If the database has states with missing countries, resolve the orphaned records and rerun the script.

### Upgrading name-based country and state tables

For an existing name-keyed installation, run `12_geography_admin.sql` and then `13_geography_ids.sql` before deploying the backend that queries IDs. The ID migration backfills UUIDs and replaces the state foreign key with `states.country_id → countries.id`. It preserves names, active flags, and existing audit values. Use `00_geography_schema.sql` for a fresh installation or an intentional reset. Running it removes both geography tables and their audit history. Use the upgrade scripts to keep existing rows.