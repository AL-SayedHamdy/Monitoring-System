# 🏗 Architecture Overview

## System Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                        YOU (DevOps)                             │
│              Browser: http://217.154.252.167:3000               │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             ↓
┌────────────────────────────────────────────────────────────────┐
│                      GRAFANA (Port 3000)                       │
│  • Beautiful Dashboards                                        │
│  • 5 Pre-built dashboards                                      │
│  • User interface for viewing metrics                          │
└────────────────────────────┬───────────────────────────────────┘
                             │
                             ↓ (reads metrics from)
┌────────────────────────────────────────────────────────────────┐
│                   PROMETHEUS (Port 9090)                       │
│  • Time-series database                                        │
│  • Stores 30 days of metrics                                   │
│  • Scrapes data every 15 seconds                               │
│  • Evaluates alert rules                                       │
└────────┬───────────────────┬───────────────────┬───────────────┘
         │                   │                   │
         ↓                   ↓                   ↓
┌──────────────┐   ┌──────────────────┐   ┌──────────────┐
│ POSTGRES     │   │ PROMETHEUS       │   │ CADVISOR     │
│ EXPORTER     │   │ (self-monitor)   │   │ (port 8080)  │
│ (port 9187)  │   │                  │   │              │
└──────┬───────┘   └──────────────────┘   └──────────────┘
       │                                    (monitors containers)
       ↓
┌────────────────────────────────────────────────────────────────┐
│          PostgreSQL Database (217.154.252.167:6432)           │
│  • postgres database                                           │
│  • fandom_tracking database                                    │
└────────────────────────────────────────────────────────────────┘


      ┌─────────────────────────────────────┐
      │  LOG AGGREGATION (Optional)         │
      ├─────────────────────────────────────┤
      │  PROMTAIL → LOKI (port 3100)       │
      │  Collects logs from all containers  │
      └─────────────────────────────────────┘
```

---

## Data Flow (Step by Step)

### Every 15 Seconds:

```
1. postgres_exporter connects to database
   ├─> Runs custom queries (from queries.yaml)
   ├─> Collects standard PostgreSQL metrics
   └─> Exposes metrics on port 9187

2. Prometheus scrapes postgres_exporter
   ├─> Fetches all metrics from :9187/metrics
   ├─> Stores in time-series database
   ├─> Evaluates alert rules
   └─> Calculates recording rules (pre-computed metrics)

3. Grafana queries Prometheus
   ├─> Dashboards automatically refresh
   ├─> Graphs update with new data
   └─> Alerts trigger if thresholds exceeded

4. You see updated dashboards in browser
   └─> Real-time view of database health
```

---

## Components Deep Dive

### 1. PostgreSQL Database (External)
**Location:** 217.154.252.167:6432
**Role:** The actual database being monitored (NOT part of monitoring stack)

**What we monitor:**
- Connection count and states
- Query execution times
- Cache hit ratios
- Transaction rates
- Table sizes and bloat
- Locks and deadlocks
- Database growth

---

### 2. postgres_exporter (Collector)
**Container:** postgres_exporter
**Port:** 9187
**Image:** quay.io/prometheuscommunity/postgres-exporter

**Job:**
- Connects to PostgreSQL every 15 seconds
- Runs SQL queries to collect metrics
- Converts database stats into Prometheus format
- Exposes metrics on /metrics endpoint

**Configuration:**
- Connection string in `docker-compose.yml` (line 14)
- Custom queries in `config/postgres-exporter/queries.yaml`

**Example metrics it collects:**
```
pg_stat_database_numbackends{datname="postgres"} 15
pg_stat_database_xact_commit{datname="postgres"} 123456
pg_stat_database_blks_hit{datname="postgres"} 890123
```

---

### 3. Prometheus (Storage & Processing)
**Container:** prometheus
**Port:** 9090
**Image:** prom/prometheus

**Job:**
- Scrapes metrics from postgres_exporter
- Stores time-series data (30 days)
- Evaluates alert rules every 30 seconds
- Calculates recording rules (pre-aggregated metrics)

**Configuration:**
- `config/prometheus/prometheus.yml` - Main config
- `config/prometheus/alerts.yml` - Alert rules
- `config/prometheus/recording-rules.yml` - Pre-computed metrics

**Storage:**
- Docker volume: `prometheus_data`
- Default retention: 30 days
- Auto-cleanup of old data

**Scrape Targets:**
```yaml
1. postgresql exporter (port 9187) - Every 15s
2. prometheus itself (port 9090) - Every 15s
3. cadvisor (port 8080) - Every 15s
4. node_exporter (remote) - Every 15s (if enabled)
```

---

### 4. Grafana (Visualization)
**Container:** grafana
**Port:** 3000
**Image:** grafana/grafana

**Job:**
- Provides web interface (dashboards)
- Queries Prometheus for data
- Creates graphs, tables, and gauges
- User authentication and permissions

**Configuration:**
- Auto-provisioned datasource (Prometheus connection)
- Auto-loaded dashboards from `dashboards/` folder
- Settings stored in `grafana_data` volume

**Dashboards:**
1. `postgres-dashboard.json` - Main overview
2. `query-analytics-dashboard.json` - Query performance
3. `security-monitoring-dashboard.json` - Access patterns
4. `server-hardware-dashboard.json` - System resources
5. `docker-monitoring-dashboard.json` - Container health

---

### 5. Loki + Promtail (Log Aggregation)
**Containers:** loki, promtail
**Port:** 3100 (Loki)
**Images:** grafana/loki, grafana/promtail

**Job:**
- Promtail collects logs from Docker containers
- Loki stores and indexes logs
- Grafana can query logs alongside metrics

**Configuration:**
- `config/loki/loki.yml` - Storage config
- `config/loki/promtail.yml` - Which logs to collect

**Status:** Currently enabled

---

### 6. cAdvisor (Container Monitoring)
**Container:** cadvisor
**Port:** 8080
**Image:** gcr.io/cadvisor/cadvisor

**Job:**
- Monitors Docker container resource usage
- Tracks CPU, memory, network for each container
- Exposed metrics to Prometheus

**Configuration:**
- Configured to monitor Docker containers only
- Disabled some metrics for WSL2 compatibility

**Status:** Currently enabled

---

## Optional Components (Commented Out)

### AlertManager (lines 93-107)
**Purpose:** Send alert notifications (email, Slack, PagerDuty)
**Status:** Disabled (alerts visible in Prometheus UI instead)

**To enable:**
1. Uncomment lines 93-107 in `docker-compose.yml`
2. Configure `config/alertmanager/alertmanager.yml`
3. Restart: `make restart`

---

### Node Exporter (lines 169-185)
**Purpose:** System metrics (CPU, memory, disk from OS level)
**Status:** Disabled (currently using remote node_exporter at 217.154.252.167:9100)

---

### Blackbox Exporter (lines 188-199)
**Purpose:** HTTP/TCP endpoint monitoring (uptime checks)
**Status:** Disabled

---

## Network Architecture

```
Docker Network: "postgres_monitoring" (bridge mode)

All containers communicate on this internal network:

grafana:3000          → prometheus:9090  (queries metrics)
prometheus:9090       → postgres_exporter:9187  (scrapes metrics)
prometheus:9090       → cadvisor:8080  (scrapes container metrics)
promtail:9080         → loki:3100  (ships logs)
grafana:3000          → loki:3100  (queries logs)

External connections:
postgres_exporter     → 217.154.252.167:6432  (monitors database)
Your browser          → 217.154.252.167:3000  (access Grafana)
```

---

## Storage Architecture

### Docker Volumes (Persistent Data)

```
prometheus_data/
├── chunks/          # Compressed time-series data
├── wal/            # Write-ahead log
└── [metadata]      # Indexes and metadata

grafana_data/
├── grafana.db      # Settings, users, dashboards
├── plugins/        # Installed Grafana plugins
└── sessions/       # User sessions

loki_data/
├── chunks/         # Compressed log data
└── [indexes]       # Log indexes

alertmanager_data/  # (if enabled)
└── notifications/  # Alert state
```

**Backup strategy:**
- Volumes persist even when containers are stopped
- `make clean` deletes ALL volumes (⚠️ data loss!)
- `make down` keeps volumes intact

---

## Configuration Files Map

```
config/
├── prometheus/
│   ├── prometheus.yml           # Scrape configs, targets
│   ├── alerts.yml              # Alert rules (3 severity levels)
│   └── recording-rules.yml     # Pre-computed metrics
│
├── postgres-exporter/
│   └── queries.yaml            # Custom PostgreSQL queries
│
├── loki/
│   ├── loki.yml               # Log storage config
│   └── promtail.yml           # Log collection config
│
├── alertmanager/              # (optional)
│   └── alertmanager.yml       # Notification routing
│
└── blackbox/                  # (optional)
    └── blackbox.yml           # HTTP probe config

grafana-provisioning/
├── datasources/
│   ├── prometheus.yml         # Auto-connect to Prometheus
│   └── loki.yml              # Auto-connect to Loki
│
└── dashboards/
    └── dashboard.yml         # Auto-load dashboards from folder

dashboards/
├── postgres-dashboard.json
├── query-analytics-dashboard.json
├── security-monitoring-dashboard.json
├── server-hardware-dashboard.json
└── docker-monitoring-dashboard.json
```

---

## Metrics Collection Detail

### Standard PostgreSQL Metrics (Built-in)
```
pg_up                              # Is database reachable?
pg_stat_database_*                 # Database-level stats
pg_stat_user_tables_*              # Table-level stats
pg_stat_activity_*                 # Current connections/queries
pg_locks_*                         # Lock information
pg_settings_*                      # PostgreSQL configuration
```

### Custom Metrics (From queries.yaml)
```
pg_stat_statements_top_queries     # Top 50 queries by DB
pg_slow_query_count_by_db         # Slow query count per DB
pg_connections_by_database        # Connection states per DB
pg_database_query_stats           # Query performance per DB
pg_table_bloat_by_database        # Table bloat metrics
```

### Recording Rules (Pre-computed)
```
postgres:connections:usage_ratio   # Connection %
postgres:connections:active_ratio  # Active connection %
postgres:cache:hit_ratio          # Cache efficiency
postgres:transactions:rate        # Transactions/second
postgres:queries:mean_time_seconds # Avg query time
```

---

## Alert Flow

```
1. Prometheus evaluates rules every 30 seconds
   └─> config/prometheus/alerts.yml

2. If threshold exceeded for duration (e.g., "for: 5m")
   └─> Alert changes from "Pending" to "Firing"

3. Alert visible in Prometheus UI
   └─> http://217.154.252.167:9090/alerts

4. (If AlertManager enabled)
   └─> Sends notification via configured channel
```

**Current state:** AlertManager disabled, alerts visible in Prometheus UI only

---

## Security Model

### Authentication:
- **Grafana:** Username/password (default: admin/SecurePass2024!)
- **Prometheus:** No authentication (accessible on network)
- **Database:** Connection string with embedded password

### Network Security:
- All services on private Docker network
- Services exposed on server IP (217.154.252.167)
- Ports 3000, 9090, 9187, 8080 accessible from network
- Database connection to same server (217.154.252.167:6432)
- **Recommendation:** Use firewall rules to restrict access

### Credentials Storage:
- Grafana password: `docker-compose.yml` environment variables
- Database password: `docker-compose.yml` connection string (URL-encoded)

---

## Performance Characteristics

### Resource Usage (Typical)
```
Container         CPU    Memory   Disk
─────────────────────────────────────
prometheus        5-10%  400MB    2-5GB (30 days data)
grafana          1-3%   200MB    500MB
postgres_exporter 1-2%   50MB     -
loki             2-5%   200MB    1-2GB
promtail         1-2%   50MB     -
cadvisor         3-5%   100MB    -
```

### Database Impact:
- postgres_exporter queries run every 15 seconds
- Queries are read-only, no writes
- Minimal impact (<1% overhead on database)

### Network Traffic:
- ~50-100 KB/s between containers
- Negligible impact on network

---

## Scalability Considerations

### Current Limits:
- **Monitored databases:** 2 (postgres, fandom_tracking)
- **Metric retention:** 30 days
- **Metrics per second:** ~1000
- **Concurrent Grafana users:** ~10-20

### To Scale Up:

**More databases:**
- Edit `config/postgres-exporter/queries.yaml`
- Add database names to `WHERE datname IN (...)` filters

**Longer retention:**
- Edit `docker-compose.yml` line 42
- Change `--storage.tsdb.retention.time=30d` to desired value
- Note: More disk space required

**More metrics:**
- Add queries to `queries.yaml`
- Adjust Prometheus scrape_interval if needed

---

## Disaster Scenarios & Recovery

### Scenario 1: Container Crashed
**Detection:** `make status` shows container as "Exited"
**Recovery:** `docker compose restart [container]`
**Impact:** Gap in metrics during downtime

### Scenario 2: Data Corruption
**Detection:** Prometheus fails to start, logs show "corruption"
**Recovery:** Delete volume, restart (loses historical data)
**Prevention:** Regular backups of volumes

### Scenario 3: Disk Full
**Detection:** Containers crash, disk usage 100%
**Recovery:** Clean Docker system, reduce retention
**Prevention:** Monitor disk space weekly

### Scenario 4: Database Unreachable
**Detection:** `pg_up 0` in metrics
**Recovery:** Check network, database server, credentials
**Impact:** No new metrics until resolved

---

## Development vs Production

### Current Setup (Production Server)
- Single host deployment at 217.154.252.167
- All services in Docker Compose
- Default passwords (should be changed)
- No TLS/SSL
- Services exposed on network
- No authentication on Prometheus/other services

### Production Hardening Recommendations:
✅ Change all default passwords immediately
✅ Enable TLS/SSL via reverse proxy (nginx/caddy)
✅ Configure firewall rules to restrict access to monitoring ports
✅ Enable AlertManager with proper notifications
✅ Set up external backups for volumes
✅ Add authentication to Prometheus (via reverse proxy)
✅ Use secrets management (not plain text passwords)
✅ Regular security updates (docker compose pull)
✅ Consider VPN or IP whitelisting for access

---

**This architecture is designed for simplicity and ease of maintenance while providing comprehensive database monitoring.**
