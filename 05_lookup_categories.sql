-- Run before 06_lookup_values.sql. Existing rows are never overwritten.
BEGIN;
CREATE TABLE IF NOT EXISTS lookup_categories (name text PRIMARY KEY, display_order integer NOT NULL, expose_in_api boolean NOT NULL DEFAULT false, is_active boolean NOT NULL DEFAULT true);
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
COMMIT;
