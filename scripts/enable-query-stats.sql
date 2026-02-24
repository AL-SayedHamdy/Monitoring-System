-- Enable pg_stat_statements for Query Analytics
-- Run this script on your PostgreSQL server as superuser

-- Check if extension is already installed
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_stat_statements') THEN
        CREATE EXTENSION pg_stat_statements;
        RAISE NOTICE 'pg_stat_statements extension created successfully';
    ELSE
        RAISE NOTICE 'pg_stat_statements extension already exists';
    END IF;
END $$;

-- Verify installation
SELECT * FROM pg_extension WHERE extname = 'pg_stat_statements';

-- Check current configuration
SHOW shared_preload_libraries;
SHOW pg_stat_statements.max;
SHOW pg_stat_statements.track;

-- View sample query statistics (if available)
SELECT
    queryid,
    LEFT(query, 50) as query_sample,
    calls,
    mean_exec_time,
    total_exec_time,
    rows
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;

-- Reset statistics (optional - use with caution)
-- SELECT pg_stat_statements_reset();