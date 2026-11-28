-- Grant system administration to exactly one existing company user.
-- Edit the email below; the user's existing role and company stay unchanged.
BEGIN;
DO $$
DECLARE
    target_email text := 'REPLACE_WITH_USER_EMAIL';
    matched_count integer;
BEGIN
    IF target_email = 'REPLACE_WITH_USER_EMAIL' OR btrim(target_email) = '' THEN
        RAISE EXCEPTION 'Replace REPLACE_WITH_USER_EMAIL with the target user email';
    END IF;
    SELECT count(*) INTO matched_count FROM users WHERE lower(email) = lower(target_email);
    IF matched_count <> 1 THEN
        RAISE EXCEPTION 'Expected exactly one matching user, found %', matched_count;
    END IF;
    IF EXISTS (SELECT 1 FROM users WHERE lower(email) = lower(target_email) AND role = 'ADMIN') THEN
        RAISE EXCEPTION 'This account has role ADMIN; restore its intended company role separately before granting this permission';
    END IF;
    UPDATE users SET is_admin = true WHERE lower(email) = lower(target_email) AND is_admin IS DISTINCT FROM true;
END $$;
COMMIT;
