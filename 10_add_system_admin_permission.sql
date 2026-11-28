-- Add the independent system administrator permission without changing company roles.
-- Run before deploying backend code that reads users.is_admin.
BEGIN;
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_admin boolean NOT NULL DEFAULT false;
COMMIT;
-- For Alembic-managed environments, run the 002_user_system_admin migration as well
-- so the database revision history is up to date.
