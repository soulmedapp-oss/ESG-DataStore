-- Existing name-keyed geography only. Apply 12_geography_admin.sql first.
BEGIN;

DO $$
DECLARE
    countries_pk text;
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_attribute
        WHERE attrelid = 'states'::regclass AND attname = 'country_name' AND NOT attisdropped
    ) THEN
        RETURN;
    END IF;

    ALTER TABLE countries ADD COLUMN id uuid NOT NULL DEFAULT gen_random_uuid();
    ALTER TABLE states
        ADD COLUMN id uuid NOT NULL DEFAULT gen_random_uuid(),
        ADD COLUMN country_id uuid;

    UPDATE states SET country_id = countries.id
        FROM countries WHERE states.country_name = countries.name;
    ALTER TABLE states ALTER COLUMN country_id SET NOT NULL;

    -- Dropping the legacy column also removes its local primary and foreign keys.
    ALTER TABLE states DROP COLUMN country_name;
    SELECT conname INTO STRICT countries_pk FROM pg_constraint
        WHERE conrelid = 'countries'::regclass AND contype = 'p';
    EXECUTE format('ALTER TABLE countries DROP CONSTRAINT %I', countries_pk);

    ALTER TABLE countries
        ADD PRIMARY KEY (id),
        ADD UNIQUE (name);
    ALTER TABLE states
        ADD PRIMARY KEY (id),
        ADD UNIQUE (country_id, name),
        ADD CONSTRAINT states_country_id_fkey FOREIGN KEY (country_id) REFERENCES countries(id);
END $$;

COMMIT;
