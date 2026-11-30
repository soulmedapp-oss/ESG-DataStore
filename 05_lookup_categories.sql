-- Reset and seed lookup_categories. This removes existing rows and audit history.
-- Also drops lookup_values; run its seed script next.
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
DROP TABLE IF EXISTS lookup_values;
DROP TABLE IF EXISTS lookup_categories;
CREATE TABLE lookup_categories (inserted_at timestamptz, inserted_by uuid, modified_at timestamptz, modified_by uuid, name text PRIMARY KEY, display_order integer NOT NULL, expose_in_api boolean NOT NULL DEFAULT false, is_active boolean NOT NULL DEFAULT true);
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Waste Types', 1, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Product Types', 2, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Purchased Goods or Service Types', 3, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Business Travel modes', 4, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Third party Travel Modes', 5, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Stationary Fuel Types', 6, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Mobile Fuel Types', 7, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Franchise Types', 8, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Process Emission Fuel Types', 9, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Refrigerant Types', 10, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Investment Types', 11, true) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Analysis Types', 12, false) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Leased Asset Types', 13, false) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Unit Types', 14, false) ON CONFLICT (name) DO NOTHING;
INSERT INTO lookup_categories (name, display_order, expose_in_api) VALUES ('Fuel Unit Types', 15, false) ON CONFLICT (name) DO NOTHING;
UPDATE lookup_categories SET inserted_at = now(), modified_at = now(), inserted_by = nullif(current_setting('app.geography_seed_admin_id', true), '')::uuid, modified_by = nullif(current_setting('app.geography_seed_admin_id', true), '')::uuid;
COMMIT;
