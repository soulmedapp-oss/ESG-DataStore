-- Reset and seed industries. This removes existing rows and audit history.
-- Also drops sub_industries; run its seed script next.
BEGIN;
DO $$
DECLARE
    seed_admin uuid := nullif(current_setting('app.geography_seed_admin_id', true), '')::uuid;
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
END $$;
DROP TABLE IF EXISTS sub_industries;
DROP TABLE IF EXISTS industries;
CREATE TABLE industries (inserted_at timestamptz, inserted_by uuid, modified_at timestamptz, modified_by uuid, id integer PRIMARY KEY, name text NOT NULL UNIQUE, is_active boolean NOT NULL DEFAULT true);
INSERT INTO industries (id, name) VALUES (1, 'Consumer goods') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (2, 'Transportation') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (3, 'Technology & communications') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (4, 'Services') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (5, 'Resource transformation') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (6, 'Renewable energy & alternative energy') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (7, 'Infrastructure') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (8, 'Health care') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (9, 'Food beverage') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (10, 'Financials') ON CONFLICT (id) DO NOTHING;
INSERT INTO industries (id, name) VALUES (11, 'Extractive & Minerals Processing') ON CONFLICT (id) DO NOTHING;
UPDATE industries SET inserted_at = now(), modified_at = now(), inserted_by = nullif(current_setting('app.geography_seed_admin_id', true), '')::uuid, modified_by = nullif(current_setting('app.geography_seed_admin_id', true), '')::uuid;
COMMIT;
