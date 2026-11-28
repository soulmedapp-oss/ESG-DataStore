-- LEGACY: Do not use for a company user; use scripts 10 and 11 instead.
-- Assign the existing system-wide ADMIN role to one user.
-- IMPORTANT: ADMIN is a separate role, not an additional company permission.
-- Changing a company user's role can affect their normal company access and login.
-- Use a dedicated administrator account; replace the email before running.
BEGIN;
DO $$
DECLARE
    target_email text := 'REPLACE_WITH_ADMIN_EMAIL';
    matched_count integer;
BEGIN
    IF target_email = 'REPLACE_WITH_ADMIN_EMAIL' OR btrim(target_email) = '' THEN
        RAISE EXCEPTION 'Replace REPLACE_WITH_ADMIN_EMAIL with the dedicated administrator email';
    END IF;
    SELECT count(*) INTO matched_count FROM users WHERE lower(email) = lower(target_email);
    IF matched_count <> 1 THEN
        RAISE EXCEPTION 'Expected exactly one matching user, found %', matched_count;
    END IF;
    UPDATE users SET role = 'ADMIN' WHERE lower(email) = lower(target_email) AND role <> 'ADMIN';
END $$;
COMMIT;
