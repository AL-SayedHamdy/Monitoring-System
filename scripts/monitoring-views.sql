-- PostgreSQL Monitoring Queries Collection
-- These queries can be used for detailed analysis and troubleshooting

-- 1. Table and Index Analytics
-- ============================

-- Find unused indexes
CREATE OR REPLACE VIEW unused_indexes AS
SELECT
    schemaname,
    tablename,
    indexname,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size,
    idx_scan,
    idx_tup_read,
    idx_tup_fetch
FROM pg_stat_user_indexes
WHERE idx_scan = 0
    AND indexrelname NOT LIKE 'pg_toast%'
ORDER BY pg_relation_size(indexrelid) DESC;

-- Find missing indexes (tables with high sequential scans)
CREATE OR REPLACE VIEW missing_indexes AS
SELECT
    schemaname,
    tablename,
    seq_scan,
    seq_tup_read,
    idx_scan,
    CASE WHEN seq_scan > 0
         THEN round(100.0 * idx_scan / (seq_scan + idx_scan), 2)
         ELSE 100 END AS index_usage_percent,
    pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS table_size
FROM pg_stat_user_tables
WHERE seq_scan > idx_scan
    AND pg_total_relation_size(schemaname||'.'||tablename) > 1048576  -- Tables > 1MB
ORDER BY seq_tup_read DESC
LIMIT 20;

-- Table bloat estimation
CREATE OR REPLACE VIEW table_bloat AS
SELECT
    schemaname,
    tablename,
    pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS total_size,
    n_live_tup,
    n_dead_tup,
    CASE WHEN n_live_tup > 0
         THEN round(100.0 * n_dead_tup / n_live_tup, 2)
         ELSE 0 END AS dead_tuple_percent,
    last_vacuum,
    last_autovacuum
FROM pg_stat_user_tables
WHERE n_dead_tup > 1000
ORDER BY n_dead_tup DESC;

-- 2. Query Performance Analytics
-- ==============================

-- Top queries by total time (requires pg_stat_statements)
CREATE OR REPLACE VIEW top_queries_by_time AS
SELECT
    substring(query, 1, 100) AS query_snippet,
    calls,
    round(total_exec_time::numeric, 2) AS total_time_ms,
    round(mean_exec_time::numeric, 2) AS mean_time_ms,
    round(max_exec_time::numeric, 2) AS max_time_ms,
    round(stddev_exec_time::numeric, 2) AS stddev_time_ms,
    rows
FROM pg_stat_statements
WHERE query NOT LIKE '%pg_stat_statements%'
ORDER BY total_exec_time DESC
LIMIT 20;

-- Queries with high I/O
CREATE OR REPLACE VIEW high_io_queries AS
SELECT
    substring(query, 1, 100) AS query_snippet,
    calls,
    shared_blks_hit + shared_blks_read AS total_blocks,
    shared_blks_hit,
    shared_blks_read,
    CASE WHEN (shared_blks_hit + shared_blks_read) > 0
         THEN round(100.0 * shared_blks_hit / (shared_blks_hit + shared_blks_read), 2)
         ELSE 0 END AS cache_hit_percent
FROM pg_stat_statements
WHERE shared_blks_read > 1000
ORDER BY shared_blks_read DESC
LIMIT 20;

-- 3. Connection and Lock Analytics
-- =================================

-- Current connections by state and application
CREATE OR REPLACE VIEW connection_summary AS
SELECT
    application_name,
    state,
    COUNT(*) AS connection_count,
    MAX(now() - state_change) AS max_duration
FROM pg_stat_activity
WHERE pid != pg_backend_pid()
GROUP BY application_name, state
ORDER BY connection_count DESC;

-- Long running queries
CREATE OR REPLACE VIEW long_running_queries AS
SELECT
    pid,
    usename,
    application_name,
    state,
    now() - query_start AS duration,
    wait_event_type,
    wait_event,
    substring(query, 1, 100) AS query_snippet
FROM pg_stat_activity
WHERE state = 'active'
    AND now() - query_start > interval '1 minute'
    AND query NOT LIKE '%pg_stat_activity%'
ORDER BY duration DESC;

-- Lock analysis
CREATE OR REPLACE VIEW current_locks AS
SELECT
    blocked_locks.pid AS blocked_pid,
    blocked_activity.usename AS blocked_user,
    blocking_locks.pid AS blocking_pid,
    blocking_activity.usename AS blocking_user,
    blocked_activity.application_name AS blocked_app,
    blocking_activity.application_name AS blocking_app,
    now() - blocked_activity.query_start AS blocked_duration,
    substring(blocked_activity.query, 1, 60) AS blocked_query,
    substring(blocking_activity.query, 1, 60) AS blocking_query
FROM pg_catalog.pg_locks blocked_locks
    JOIN pg_catalog.pg_stat_activity blocked_activity ON blocked_activity.pid = blocked_locks.pid
    JOIN pg_catalog.pg_locks blocking_locks
        ON blocking_locks.locktype = blocked_locks.locktype
        AND blocking_locks.database IS NOT DISTINCT FROM blocked_locks.database
        AND blocking_locks.relation IS NOT DISTINCT FROM blocked_locks.relation
        AND blocking_locks.page IS NOT DISTINCT FROM blocked_locks.page
        AND blocking_locks.tuple IS NOT DISTINCT FROM blocked_locks.tuple
        AND blocking_locks.virtualxid IS NOT DISTINCT FROM blocked_locks.virtualxid
        AND blocking_locks.transactionid IS NOT DISTINCT FROM blocked_locks.transactionid
        AND blocking_locks.classid IS NOT DISTINCT FROM blocked_locks.classid
        AND blocking_locks.objid IS NOT DISTINCT FROM blocked_locks.objid
        AND blocking_locks.objsubid IS NOT DISTINCT FROM blocked_locks.objsubid
        AND blocking_locks.pid != blocked_locks.pid
    JOIN pg_catalog.pg_stat_activity blocking_activity ON blocking_activity.pid = blocking_locks.pid
WHERE NOT blocked_locks.granted;

-- 4. Backup and Replication Monitoring
-- ====================================

-- Last backup info (if using pg_stat_archiver)
CREATE OR REPLACE VIEW backup_status AS
SELECT
    archived_count,
    last_archived_wal,
    last_archived_time,
    failed_count,
    last_failed_wal,
    last_failed_time,
    CASE
        WHEN last_archived_time IS NOT NULL
        THEN now() - last_archived_time
        ELSE NULL
    END AS time_since_last_archive
FROM pg_stat_archiver;

-- Replication status
CREATE OR REPLACE VIEW replication_status AS
SELECT
    client_addr,
    usename,
    application_name,
    state,
    sent_lsn,
    write_lsn,
    flush_lsn,
    replay_lsn,
    pg_wal_lsn_diff(sent_lsn, replay_lsn) AS replication_lag_bytes,
    sync_priority,
    sync_state
FROM pg_stat_replication;

-- 5. Database Health Summary
-- ==========================

CREATE OR REPLACE VIEW database_health_summary AS
SELECT
    current_timestamp AS check_time,
    (SELECT COUNT(*) FROM pg_stat_activity) AS total_connections,
    (SELECT COUNT(*) FROM pg_stat_activity WHERE state = 'active') AS active_connections,
    (SELECT COUNT(*) FROM pg_stat_activity WHERE state = 'idle in transaction') AS idle_in_transaction,
    (SELECT COUNT(*) FROM pg_stat_activity WHERE wait_event IS NOT NULL) AS waiting_connections,
    (SELECT MAX(now() - query_start) FROM pg_stat_activity WHERE state = 'active') AS longest_query_duration,
    (SELECT pg_size_pretty(SUM(pg_database_size(datname))) FROM pg_database) AS total_database_size,
    (SELECT COUNT(*) FROM pg_stat_user_tables WHERE n_dead_tup > 1000) AS tables_needing_vacuum,
    (SELECT COUNT(*) FROM current_locks) AS current_lock_waits,
    (SELECT round(100.0 * SUM(blks_hit) / NULLIF(SUM(blks_hit + blks_read), 0), 2) FROM pg_stat_database) AS cache_hit_ratio;

-- 6. Security Monitoring
-- ======================

-- Failed authentication attempts (requires log_line_prefix with %u %d)
CREATE OR REPLACE VIEW authentication_failures AS
SELECT
    usename,
    datname,
    COUNT(*) AS failure_count,
    MAX(backend_start) AS last_failure
FROM pg_stat_activity
WHERE state = 'idle'
    AND query LIKE '%authentication failed%'
GROUP BY usename, datname
ORDER BY failure_count DESC;

-- User privileges audit
CREATE OR REPLACE VIEW user_privileges AS
SELECT
    grantee,
    table_schema,
    table_name,
    privilege_type
FROM information_schema.role_table_grants
WHERE grantee NOT IN ('postgres', 'pg_database_owner')
ORDER BY grantee, table_schema, table_name;

-- Connection sources
CREATE OR REPLACE VIEW connection_sources AS
SELECT
    client_addr,
    usename,
    application_name,
    COUNT(*) AS connection_count,
    MAX(backend_start) AS last_connection
FROM pg_stat_activity
WHERE client_addr IS NOT NULL
GROUP BY client_addr, usename, application_name
ORDER BY connection_count DESC;

-- Grant SELECT on all monitoring views to a monitoring user
DO $$
DECLARE
    view_name TEXT;
BEGIN
    FOR view_name IN
        SELECT viewname FROM pg_views
        WHERE schemaname = 'public'
        AND viewname IN (
            'unused_indexes', 'missing_indexes', 'table_bloat',
            'top_queries_by_time', 'high_io_queries',
            'connection_summary', 'long_running_queries', 'current_locks',
            'backup_status', 'replication_status', 'database_health_summary',
            'authentication_failures', 'user_privileges', 'connection_sources'
        )
    LOOP
        EXECUTE format('GRANT SELECT ON %I TO postgres', view_name);
    END LOOP;
END $$;