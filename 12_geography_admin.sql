-- Apply after the application, countries and states bootstrap scripts.
BEGIN;

ALTER TABLE countries
    ADD COLUMN IF NOT EXISTS inserted_at timestamptz,
    ADD COLUMN IF NOT EXISTS inserted_by uuid,
    ADD COLUMN IF NOT EXISTS modified_at timestamptz,
    ADD COLUMN IF NOT EXISTS modified_by uuid;

ALTER TABLE states
    ALTER COLUMN country_name SET NOT NULL,
    ADD COLUMN IF NOT EXISTS inserted_at timestamptz,
    ADD COLUMN IF NOT EXISTS inserted_by uuid,
    ADD COLUMN IF NOT EXISTS modified_at timestamptz,
    ADD COLUMN IF NOT EXISTS modified_by uuid;

-- Match the relationship by columns so older constraint names are supported.
DO $$
DECLARE
    country_column smallint;
    state_column smallint;
    existing record;
    has_cascade boolean := false;
BEGIN
    SELECT attnum INTO STRICT country_column FROM pg_attribute
        WHERE attrelid = 'countries'::regclass AND attname = 'name';
    SELECT attnum INTO STRICT state_column FROM pg_attribute
        WHERE attrelid = 'states'::regclass AND attname = 'country_name';

    FOR existing IN
        SELECT conname, confupdtype, confdeltype FROM pg_constraint
        WHERE contype = 'f'
            AND conrelid = 'states'::regclass AND confrelid = 'countries'::regclass
            AND conkey = ARRAY[state_column] AND confkey = ARRAY[country_column]
    LOOP
        IF existing.confupdtype = 'c' AND existing.confdeltype = 'a' THEN
            EXECUTE format('ALTER TABLE states VALIDATE CONSTRAINT %I', existing.conname);
            has_cascade := true;
        ELSE
            EXECUTE format('ALTER TABLE states DROP CONSTRAINT %I', existing.conname);
        END IF;
    END LOOP;

    IF NOT has_cascade THEN
        ALTER TABLE states ADD CONSTRAINT states_country_name_fkey
            FOREIGN KEY (country_name) REFERENCES countries(name)
            ON UPDATE CASCADE ON DELETE NO ACTION;
    END IF;
END $$;

COMMIT;
