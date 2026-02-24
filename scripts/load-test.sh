#!/bin/bash

# PostgreSQL Load Testing Suite
# Simulates various database load scenarios for monitoring validation

HOST="217.154.252.167"
PORT="6432"
USER="postgres"
DATABASE="postgres"
export PGPASSWORD='Fandom123@'

echo "PostgreSQL Load Testing Suite"
echo "============================="

# Function to run a test scenario
run_test() {
    local test_name=$1
    local clients=$2
    local threads=$3
    local duration=$4
    local script=$5

    echo ""
    echo "Running: $test_name"
    echo "Clients: $clients, Threads: $threads, Duration: ${duration}s"
    echo "----------------------------------------"

    if [ -z "$script" ]; then
        pgbench -h $HOST -p $PORT -U $USER -c $clients -j $threads -T $duration --progress=5 $DATABASE
    else
        pgbench -h $HOST -p $PORT -U $USER -c $clients -j $threads -T $duration -f $script --progress=5 $DATABASE
    fi

    echo "Test '$test_name' completed"
    echo "----------------------------------------"
    sleep 5
}

# Initialize pgbench tables if needed
initialize_pgbench() {
    echo "Initializing pgbench tables..."
    pgbench -h $HOST -p $PORT -U $USER -i -s 10 $DATABASE 2>/dev/null || echo "Tables already exist"
}

# Test 1: Connection Spike Test
connection_spike_test() {
    run_test "Connection Spike Test" 50 4 30 ""
}

# Test 2: Long Running Query Test
long_query_test() {
    cat > /tmp/long_query.sql << 'EOF'
SELECT pg_sleep(5);
SELECT COUNT(*) FROM pg_stat_activity;
SELECT
    pid,
    now() - query_start AS duration,
    query
FROM pg_stat_activity
WHERE state = 'active'
ORDER BY duration DESC
LIMIT 5;
EOF
    run_test "Long Running Query Test" 5 2 20 "/tmp/long_query.sql"
}

# Test 3: Heavy Write Load
write_load_test() {
    cat > /tmp/write_test.sql << 'EOF'
BEGIN;
INSERT INTO pgbench_history (tid, bid, aid, delta, mtime)
VALUES (1, 1, 1, 100, CURRENT_TIMESTAMP);
UPDATE pgbench_accounts SET abalance = abalance + 100 WHERE aid = 1;
UPDATE pgbench_tellers SET tbalance = tbalance + 100 WHERE tid = 1;
UPDATE pgbench_branches SET bbalance = bbalance + 100 WHERE bid = 1;
COMMIT;
EOF
    run_test "Heavy Write Load Test" 20 4 60 "/tmp/write_test.sql"
}

# Test 4: Read Heavy Load
read_load_test() {
    cat > /tmp/read_test.sql << 'EOF'
SELECT COUNT(*) FROM pgbench_accounts;
SELECT * FROM pgbench_accounts WHERE aid = floor(random() * 1000000 + 1)::int;
SELECT a.*, t.*
FROM pgbench_accounts a
JOIN pgbench_tellers t ON a.bid = t.bid
WHERE a.aid < 100;
EOF
    run_test "Read Heavy Load Test" 30 4 45 "/tmp/read_test.sql"
}

# Test 5: Mixed Workload
mixed_workload_test() {
    run_test "Mixed Workload Test" 25 4 60 ""
}

# Test 6: Lock Contention Test
lock_contention_test() {
    cat > /tmp/lock_test.sql << 'EOF'
BEGIN;
SELECT * FROM pgbench_accounts WHERE aid = 1 FOR UPDATE;
SELECT pg_sleep(0.1);
UPDATE pgbench_accounts SET abalance = abalance + 1 WHERE aid = 1;
COMMIT;
EOF
    run_test "Lock Contention Test" 15 3 30 "/tmp/lock_test.sql"
}

# Test 7: Connection Pool Stress
connection_pool_test() {
    echo "Running: Connection Pool Stress Test"
    echo "Creating rapid connections..."
    for i in {1..50}; do
        psql -h $HOST -p $PORT -U $USER -d $DATABASE -c "SELECT 1;" &
    done
    wait
    echo "Connection Pool Test completed"
    sleep 5
}

# Menu
show_menu() {
    echo ""
    echo "Select Test Scenario:"
    echo "1) Initialize pgbench tables"
    echo "2) Connection Spike Test (50 clients)"
    echo "3) Long Running Query Test"
    echo "4) Heavy Write Load Test"
    echo "5) Read Heavy Load Test"
    echo "6) Mixed Workload Test"
    echo "7) Lock Contention Test"
    echo "8) Connection Pool Stress Test"
    echo "9) Run All Tests"
    echo "0) Exit"
    echo ""
}

# Main execution
if [ "$1" == "--all" ]; then
    initialize_pgbench
    connection_spike_test
    long_query_test
    write_load_test
    read_load_test
    mixed_workload_test
    lock_contention_test
    connection_pool_test
    echo ""
    echo "All tests completed!"
    echo "Check your Grafana dashboard for results."
else
    while true; do
        show_menu
        read -p "Enter choice: " choice

        case $choice in
            1) initialize_pgbench ;;
            2) connection_spike_test ;;
            3) long_query_test ;;
            4) write_load_test ;;
            5) read_load_test ;;
            6) mixed_workload_test ;;
            7) lock_contention_test ;;
            8) connection_pool_test ;;
            9)
                initialize_pgbench
                connection_spike_test
                long_query_test
                write_load_test
                read_load_test
                mixed_workload_test
                lock_contention_test
                connection_pool_test
                ;;
            0)
                echo "Exiting..."
                exit 0
                ;;
            *)
                echo "Invalid option"
                ;;
        esac
    done
fi