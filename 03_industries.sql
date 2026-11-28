-- industries: run scripts in numerical order.
-- Adds missing rows only; existing values and active flags remain unchanged.
BEGIN;
DO $$ BEGIN IF to_regclass(format('%I.%I', current_schema(), 'master_industries')) IS NOT NULL THEN IF to_regclass(format('%I.%I', current_schema(), 'industries')) IS NOT NULL THEN RAISE EXCEPTION 'Both master_industries and industries exist; resolve before continuing'; END IF; EXECUTE format('ALTER TABLE %I.%I RENAME TO %I', current_schema(), 'master_industries', 'industries'); END IF; END $$;
CREATE TABLE IF NOT EXISTS industries (id integer PRIMARY KEY, name text NOT NULL UNIQUE, is_active boolean NOT NULL DEFAULT true);
ALTER TABLE industries ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;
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
COMMIT;
