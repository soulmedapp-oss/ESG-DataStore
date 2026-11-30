-- Reset geography tables, then run 01_countries.sql and 02_states.sql.
-- Running this script deletes existing countries, states, and their audit history.
BEGIN;

DROP TABLE IF EXISTS states;
DROP TABLE IF EXISTS countries;

CREATE TABLE countries (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL UNIQUE,
    is_active boolean NOT NULL DEFAULT true,
    inserted_at timestamptz,
    inserted_by uuid,
    modified_at timestamptz,
    modified_by uuid
);

CREATE TABLE states (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    country_id uuid NOT NULL,
    name text NOT NULL,
    display_order integer NOT NULL,
    is_active boolean NOT NULL DEFAULT true,
    inserted_at timestamptz,
    inserted_by uuid,
    modified_at timestamptz,
    modified_by uuid,
    UNIQUE (country_id, name),
    CONSTRAINT states_country_id_fkey FOREIGN KEY (country_id) REFERENCES countries(id)
);

COMMIT;
