-- FOOD-109: пользователь inspector для проверки работы.
BEGIN;
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'inspector') THEN
        CREATE ROLE inspector WITH LOGIN PASSWORD 'NetoSQL2025';
    END IF;
END;
$$;

DO $$
BEGIN
    EXECUTE format('GRANT CONNECT ON DATABASE %I TO inspector', current_database());
END;
$$;

GRANT ALL PRIVILEGES ON SCHEMA vizgaleva_food TO inspector;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA vizgaleva_food TO inspector;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA vizgaleva_food TO inspector;
GRANT ALL PRIVILEGES ON ALL ROUTINES IN SCHEMA vizgaleva_food TO inspector;
DO $$
DECLARE
    t record;
BEGIN
    FOR t IN SELECT typname FROM pg_type
              WHERE typnamespace = 'vizgaleva_food'::regnamespace AND typtype = 'e'
    LOOP
        EXECUTE format('GRANT USAGE ON TYPE vizgaleva_food.%I TO inspector', t.typname);
    END LOOP;
END;
$$;
GRANT USAGE ON SCHEMA information_schema TO inspector;
GRANT USAGE ON SCHEMA pg_catalog         TO inspector;
GRANT SELECT ON information_schema.tables TO inspector;
GRANT SELECT ON pg_catalog.pg_tables      TO inspector;
GRANT USAGE ON SCHEMA exts TO inspector;
GRANT EXECUTE ON FUNCTION exts.uuid_generate_v4() TO inspector;

COMMIT;
