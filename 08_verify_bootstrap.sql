-- Read-only staging verification. Compare counts with the reviewed release data.
SELECT current_database() AS database_name, current_schema() AS schema_name;
SELECT 'questions' AS table_name, COUNT(*) AS row_count FROM questions
UNION ALL SELECT 'countries', COUNT(*) FROM countries
UNION ALL SELECT 'states', COUNT(*) FROM states
UNION ALL SELECT 'industries', COUNT(*) FROM industries
UNION ALL SELECT 'sub_industries', COUNT(*) FROM sub_industries
UNION ALL SELECT 'lookup_categories', COUNT(*) FROM lookup_categories
UNION ALL SELECT 'lookup_values', COUNT(*) FROM lookup_values
ORDER BY table_name;
SELECT version_num FROM alembic_version;
SELECT seed_key, applied_at FROM seed_history WHERE seed_key = 'initial_questions_v1';
