-- Requires the application users table and 10_add_system_admin_permission.sql.
-- Optional app.geography_admin_* settings override the template values documented in README.md.
BEGIN;

DO $$
DECLARE
    admin_username text := coalesce(nullif(btrim(current_setting('app.geography_admin_username', true)), ''), 'sysadmin');
    admin_email text := lower(coalesce(nullif(btrim(current_setting('app.geography_admin_email', true)), ''), 'sysadmin@cleaffo.com'));
    admin_hash text := current_setting('app.geography_admin_password_hash', true);
    admin_id uuid;
BEGIN
    IF admin_username IS NULL OR length(admin_username) NOT BETWEEN 3 AND 50
        OR admin_email IS NULL OR length(admin_email) > 100
        OR admin_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' THEN
        RAISE EXCEPTION 'Set a valid geography administrator username and email';
    END IF;

    LOCK TABLE users IN SHARE ROW EXCLUSIVE MODE;
    IF (SELECT count(*) FROM users WHERE lower(username) = lower(admin_username)
            OR lower(email) = admin_email) > 1 THEN
        RAISE EXCEPTION 'The geography administrator username or email matches multiple users';
    END IF;

    SELECT id INTO admin_id FROM users
        WHERE username = admin_username AND lower(email) = admin_email
            AND role = 'ADMIN' AND is_admin;

    IF admin_id IS NULL THEN
        IF EXISTS (SELECT 1 FROM users WHERE lower(username) = lower(admin_username)
                OR lower(email) = admin_email) THEN
            RAISE EXCEPTION 'The username or email is already in use by a different account';
        END IF;
        IF nullif(admin_hash, '') IS NULL
            AND admin_username = 'sysadmin' AND admin_email = 'sysadmin@cleaffo.com' THEN
            -- The randomly generated template password was discarded.
            admin_hash := '$2b$12$8W.WkGbL5CysTPasvtmyxe6uukCEfMjnVdCIFsRAFvs6zF3iNNAY6';
        END IF;
        IF admin_hash IS NULL OR admin_hash !~ '^[$]2[aby][$](1[0-5])[$][./A-Za-z0-9]{53}$' THEN
            RAISE EXCEPTION 'Supply a bcrypt password hash with cost 10 through 15';
        END IF;
        INSERT INTO users (
            username, email, password_hash, first_name, last_name, phone_number,
            role, is_admin, email_verified, company_role, plan_type
        ) VALUES (
            admin_username, admin_email, admin_hash, 'System', 'Administrator', '',
            'ADMIN', true, false, 'System administrator', 'FREE'
        ) RETURNING id INTO admin_id;
    END IF;

    PERFORM set_config('app.geography_seed_admin_id', admin_id::text, false);
    PERFORM set_config('app.geography_admin_password_hash', '', false);
END $$;

COMMIT;
