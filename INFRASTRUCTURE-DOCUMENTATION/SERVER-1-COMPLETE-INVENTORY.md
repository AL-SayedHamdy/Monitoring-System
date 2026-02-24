# Server 1 Complete Infrastructure Documentation

**Server Name:** Testing server + Production Database Server
**IP Address:** 217.154.252.167
**Role:** PRIMARY - Grafana, Prometheus, PostgreSQL Production Database, Redis, pgpool2
**Status:** Production - CRITICAL (Multi-purpose server)
**Security Status:** NOT HARDENED
**Last Updated:** October 23, 2025

---

## CRITICAL WARNING

**This server serves dual purposes:**
1. **Primary monitoring infrastructure** (Grafana, Prometheus)
2. **Production PostgreSQL database** (ports 5432, 6432 with pgpool2)
3. **Production Redis cache** (port 6379)
4. **Fan profiling application**

**High Risk Configuration:**
- Single point of failure for BOTH monitoring AND production database
- Security NOT hardened (unlike Server 2)
- User `sayad` has limited sudo access
- PostgreSQL replicating to Server 3 (74.208.234.121)

---

## Table of Contents

1. [Hardware and System Specifications](#hardware-and-system-specifications)
2. [Operating System Configuration](#operating-system-configuration)
3. [Network Configuration](#network-configuration)
4. [Security Configuration](#security-configuration)
5. [Production Database Services](#production-database-services)
6. [Monitoring Services (Docker)](#monitoring-services-docker)
7. [Data Storage and Volumes](#data-storage-and-volumes)
8. [Configuration Files Inventory](#configuration-files-inventory)
9. [Access and Credentials](#access-and-credentials)
10. [Dependencies and Integrations](#dependencies-and-integrations)
11. [Critical Warnings and Risks](#critical-warnings-and-risks)

---

## Hardware and System Specifications

### Physical/Virtual Server

**Hosting Information:**
- Provider: 
- Server Type: Virtual Private Server (VPS)
- Location: 

### Hardware Resources

**CPU:**
- Model: AMD EPYC-Milan Processor
- Cores: 12 (6 cores × 2 threads per core)
- Architecture: x86_64

**Memory:**
- Total RAM: 24 GB (23 GiB)
- Current Usage: 10 GB (49%)
- Available: 11 GB
- Swap: 0 GB (disabled)

**Storage:**
- Total Disk: 698 GB (/dev/vda1)
- Used: 170 GB (24%)
- Available: 529 GB
- Filesystem: ext4
- Boot Partition: 105 MB (/dev/vda15, EFI)

### System Performance Metrics (At Documentation Time)

**Load Average:** 1.3 (moderate load, database activity)
**Processes:** 375 running (high - database server)
**Active Database Connections:** 50+ PostgreSQL processes visible
**Memory Usage:** 49% (PostgreSQL consuming significant RAM)

---

## Operating System Configuration

### OS Details

**Distribution:**
- Name: Ubuntu Server
- Version: 22.04.5 LTS (Jammy Jellyfish)
- Kernel: 5.15.0-157-generic (newer than Server 2: 5.15.0-152)
- Architecture: x86_64

**System Updates:**
- Available updates: 14 standard, 3 security
- System restart required: Yes
- Ubuntu 24.04 LTS available (not upgraded)

**Hostname:** ubuntu (default, not customized)

---

## Network Configuration

### Network Interfaces

**Primary Interface: ens6**
- IP Address: 217.154.252.167/32
- MAC: 02:01:e3:25:ad:da
- State: UP
- MTU: 1500

**Docker Bridges:**
- docker0: 172.17.0.1/16 (default bridge, IN USE)
- br-0b3dfafab839: 172.18.0.1/16 (monitoring network)
- br-27d86c94981d: 172.19.0.1/16 (another custom network)

**Container Network Interfaces:**
- Multiple veth pairs (8+ active containers)

### Listening Ports (Public Services)

| Port | Service | Type | Purpose |
|------|---------|------|---------|
| 22 | SSH | System | Remote access |
| 53 | systemd-resolved | System | Local DNS stub |
| 3000 | Grafana | Docker | Monitoring UI |
| 3100 | Loki | Docker | Log aggregation |
| **5432** | **PostgreSQL** | **System** | **Production database (standard port)** |
| **6379** | **Redis** | **System** | **Production cache** |
| **6432** | **pgpool2** | **System** | **PostgreSQL connection pooler** |
| 8080 | cAdvisor | Docker | Container metrics |
| 9090 | Prometheus | Docker | Metrics storage |
| 9100 | node_exporter | **System service** | System metrics |
| 9187 | PostgreSQL Exporter | Docker | PostgreSQL metrics |
| 9898 | Unknown | Unknown | To be investigated |
| 33461 | Unknown | Localhost | To be investigated |
| 44935 | Unknown | Localhost | To be investigated |

**Critical Note:** Ports 5432, 6432, 6379 indicate this is a **PRODUCTION DATABASE SERVER**, not just monitoring!

---

## Security Configuration

### SSH Configuration

**SECURITY WARNING: NOT HARDENED**

**SSH Service:** OpenBSD Secure Shell server
**Status:** Active (running)
**Port:** 22

**Access Method:**
- User: `sayad` (non-root user)
- Authentication: **password-based** (not confirmed as hardened)
- sudo access: **LIMITED** (cannot run ufw, other critical admin commands)

**SSH Keys:**
- Location: /home/sayad/.ssh/
- Key type: 
- authorized_keys: 

**Security Status:**
- Password authentication: **enabled**
- Root login: **enabled**
- fail2ban: **NOT INSTALLED** (server vulnerable to brute force)
- SSH hardening: **NOT APPLIED**

**Risk Level: HIGH**

**Recommendation:**
1. Apply same SSH hardening as Server 2
2. Install and configure fail2ban immediately
3. Consider creating monitoring-specific user (separation of concerns)

---

## Production Database Services

**CRITICAL: Server 1 is a production database server!**

### PostgreSQL Database (System Service)

**Version:** PostgreSQL 14.19
**Installation:** System package
**Service:** systemd

**Listening Ports:**
- Port 5432: Standard PostgreSQL port (direct connections)
- Port 6432: pgpool2 connection pooler (recommended client port)

**Configuration:**
- Data directory: /var/lib/postgresql/14/main
- Config file: /etc/postgresql/14/main/postgresql.conf
- Service user: postgres

**Active Processes:**
- Main postgres process (PID 400494)
- Logger, checkpointer, background writer, WAL writer
- Autovacuum launcher
- Archiver (WAL archiving active)
- Stats collector
- Logical replication launcher
- WAL sender (streaming replication to 74.208.234.121 - Server 3!)

**Active Database Connections (Sample):**
- Multiple connections from 217.154.252.167 (self/monitoring)
- Connections from 103.91.141.239 (external client)
- Connections from 49.144.66.103, 49.144.67.104 (external clients)
- Databases in use: postgres, fandom_tracking, message_analysis

**Replication:**
- WAL sender active: Streaming to 74.208.234.121:40350
- Replication user: replicator
- **Server 3 is a replication slave of Server 1 PostgreSQL!**

**Health:**
- Checkpointer active
- Autovacuum running
- WAL archiving ongoing (archiving 00000003000000A30000003F)

### pgpool2 (Connection Pooler)

**Version:** pgpool-II (version to be determined)
**Port:** 6432
**Purpose:** Connection pooling, load balancing, failover for PostgreSQL

**Active Processes:**
- Main pgpool process (PID 400646)
- 50+ worker processes (pgpool: wait for connection request)
- Active connections from:
  - 172.18.0.2 (Docker container - postgres_exporter)
  - ip217-154-252-167.pbiaas.com (self)
  - ip74-208-113-3.pbiaas.com (Server 2)
  - dsl.49.144.67.104.pldt.net (external client)
  - dsl.49.144.66.103.pldt.net (external client)

**Purpose:**
- Connection pooling (reduce PostgreSQL overhead)
- Query routing
- Load balancing (if multiple PostgreSQL servers)
- Failover management
- Health checking

**Configuration:** /etc/pgpool-II/pgpool.conf (cannot read with sayad user)

### Redis (Caching Service)

**Version:** [To be determined]
**Port:** 6379
**User:** lxd (interesting - running under LXD user)
**Process:** redis-server *:6379
**Uptime:** Since October 7 (2+ weeks)
**CPU Usage:** 69+ hours total

**Purpose:**
- Application caching layer
- Session storage
- Fast data access for Fan-Profiling or other applications

**Configuration:** [To be determined - likely /etc/redis/ or custom config]

---

## Monitoring Services (Docker)

**Docker Compose Stack:** ~/Monitoring-System/
**Network:** postgres_monitoring (172.18.0.0/16)
**Compose Version:** 1.29.2

### Service: Grafana

**Container:** grafana
**Image:** grafana/grafana:latest
**Status:** Up 24 hours (healthy)
**Port:** 3000 (HTTP)
**Protocol:** HTTP (no HTTPS configured)

**Volumes:**
- grafana_data → /var/lib/grafana
- ./grafana-provisioning → /etc/grafana/provisioning
- ./dashboards → /var/lib/grafana/dashboards

**Environment Variables:**
- GRAFANA_USER, GRAFANA_PASSWORD (from .env)
- SERVER_IP, SMTP credentials (from .env)

**Dashboards (7 dashboards):**
- all-servers-monitoring-v2.json (19KB)
- clean-servers-monitoring.json (11KB)
- infrastructure-ha-dashboard.json (38KB)
- load-balancer-dashboard.json (11KB)
- postgres-dashboard.json (18KB)
- security-monitoring-dashboard.json (13KB)
- unified-infrastructure-dashboard.json (17KB)

**Data Sources:**
- Prometheus (http://prometheus:9090)
- Loki (http://loki:3100)

### Service: Prometheus

**Container:** prometheus
**Image:** prom/prometheus:latest
**Status:** Up 23 hours (healthy)
**Port:** 9090 (HTTP)
**Authentication:** **NOT CONFIGURED** (unlike Server 2)

**Data Volume:**
- prometheus_data: 1.796 GB (much larger than Server 2's 404MB)
- Reason: Collecting metrics from more sources and longer history

**Scrape Targets:**
- postgresql (postgres_exporter:9187) - Local PostgreSQL monitoring
- prometheus (localhost:9090) - Self-monitoring
- node (217.154.252.167:9100, 74.208.113.3:9100) - Server 1 and Server 2 system metrics
- cadvisor (cadvisor:8080, 74.208.113.3:8080) - Server 1 and Server 2 containers
- haproxy (74.208.234.121:8404) - Load balancer metrics

**Configuration Files:**
- prometheus.yml (main config)
- alerts.yml (alert rules)
- recording-rules.yml (pre-computed metrics)
- **NO web-config.yml** (no authentication configured)

**Modified (uncommitted):**
- config/prometheus/prometheus.yml has local changes
- Need to commit or document what changed

### Service: PostgreSQL Exporter

**Container:** postgres_exporter
**Image:** quay.io/prometheuscommunity/postgres-exporter:latest
**Status:** Up 2 days (healthy)
**Port:** 9187

**Connection:**
- Connects to **local PostgreSQL** on this server
- Database: postgres and fandom_tracking
- Via: localhost or 217.154.252.167:6432

**Also runs as SYSTEM SERVICE:**
- Process ID: 3200261
- User: nobody
- Binary: /bin/postgres_exporter
- **Note:** Both Docker container AND system service running!
- **Potential conflict or duplication**

### Service: cAdvisor

**Container:** cadvisor
**Image:** gcr.io/cadvisor/cadvisor:v0.47.0
**Status:** Up 2 days (healthy)
**Port:** 8080

**Monitoring:**
- All Docker containers on Server 1
- Includes: Grafana, Prometheus, Loki, Promtail, postgres_exporter
- Also: dev-event-intake, dev-redis, watchtower (application containers)

### Service: Loki

**Container:** loki
**Status:** Up 2 days
**Port:** 3100
**Volume:** loki_data (31.18 MB)

### Service: Promtail

**Container:** promtail
**Status:** Up
**Purpose:** Log collection and shipping to Loki

### Service: node_exporter (SYSTEM SERVICE)

**NOT a Docker container - runs as systemd service!**

**Service:** node_exporter.service
**Status:** Active (running since October 3, 2025)
**Uptime:** 2 weeks 6 days
**User:** nobody
**Binary:** /usr/local/bin/node_exporter
**Port:** 9100 (system-wide)
**Startup:** Enabled (starts on boot)

**Purpose:**
- Exposes system-level metrics for Prometheus
- CPU, memory, disk, network statistics

---

## Additional Application Containers

### dev-event-intake

**Container:** dev-event-intake
**Image:** of-automation-layer-event-intake (custom built)
**Status:** Up 2 weeks
**Purpose:** Event intake processing (Fan application)
**Port:** Not exposed externally

### dev-redis

**Container:** dev-redis
**Image:** redis:7-alpine
**Status:** Up 2 weeks (healthy)
**Port:** 6379 (exposed publicly!)
**Purpose:** Redis cache for applications

**SECURITY WARNING:**
- Redis exposed on 0.0.0.0:6379 (public internet!)
- High security risk if no authentication configured
- Should be restricted to localhost or application IPs only

### watchtower

**Container:** watchtower
**Image:** containrrr/watchtower
**Status:** Up 2 weeks (healthy)
**Port:** 8080 (internal, not exposed)
**Purpose:** Automatic Docker container updates

**Configuration:** Monitors containers and auto-updates to latest images

---

## Data Storage and Volumes

### Monitoring Data Volumes

**prometheus_data:**
- Active: monitoring-system_prometheus_data (1.796 GB)
- Orphaned: monitoring_system_prometheus_data (543.9 MB old data)
- **Total:** 2.3+ GB for Prometheus data
- **Much larger than Server 2** (collecting more sources)

**grafana_data:**
- Active: monitoring-system_grafana_data (45.34 MB)
- Orphaned: monitoring_system_grafana_data (44.91 MB)
- **Duplicate volumes exist** (old naming convention)

**loki_data:**
- Active: monitoring-system_loki_data (31.18 MB)
- Orphaned: monitoring_system_loki_data (33.09 MB)

**Orphaned Volumes (can be cleaned):**
- 12 unnamed volumes (random IDs)
- Total orphaned: ~550 MB
- Can reclaim with: `docker volume prune`

### PostgreSQL Data (System Service)

**Location:** /var/lib/postgresql/14/main/
**Size:** [Need root/postgres user to check - estimate 50-100+ GB based on usage]
**WAL Archives:** Actively archiving (00000003000000A3...)

**Backup Status:** pgbackrest configured (archive-push command visible)

---

## Configuration Files Inventory

### Monitoring System Repository

**Location:** /home/sayad/Monitoring-System/
**Git Repository:** https://github.com/Fandom-Agency/Monitoring-System.git
**Branch:** main
**Status:** Local changes not committed

**Modified Files (Uncommitted):**
1. config/prometheus/prometheus.yml (changes need review)
2. docker-compose.yml (changes need review)
3. grafana-provisioning/dashboards/dashboard.yml (changes need review)

**Action Required:** Review and commit or discard changes

### Configuration Structure

**config/prometheus/:**
- prometheus.yml (main config)
- alerts.yml (alert rules)
- recording-rules.yml (pre-computed metrics)
- **Missing:** web-config.yml (no auth configured)
- **Missing:** .htpasswd (no password file)

**config/postgres-exporter/:**
- queries.yaml (custom PostgreSQL queries)
- queries.yaml.backup

**config/loki/:**
- loki.yml (Loki server config)
- promtail.yml (log collection config)

**config/alertmanager/:**
- alertmanager.yml (not used - service disabled)

**config/blackbox/:**
- blackbox.yml (blackbox exporter - service disabled)

**grafana-provisioning/:**
- datasources/prometheus.yml
- datasources/loki.yml
- dashboards/dashboard.yml

**dashboards/:**
- 7 JSON dashboard files

**scripts/:**
- enable-query-stats.sql (PostgreSQL extension setup)
- load-test.sh (performance testing script)
- monitoring-views.sql (PostgreSQL views for monitoring)

**reporter/:**
- health-report-generator.py (Python script)
- Dockerfile (for containerizing reporter)

### Environment Variables

**File:** /home/sayad/Monitoring-System/.env
**Permissions:** 664 (rw-rw-r--) - **TOO PERMISSIVE**
**Owner:** sayad:sayad
**Size:** 302 bytes

**Variables:**
- POSTGRES_PASSWORD_ENCODED
- POSTGRES_HOST (likely 217.154.252.167)
- POSTGRES_PORT (likely 6432)
- GRAFANA_USER (likely admin)
- GRAFANA_PASSWORD
- SMTP_USER
- SMTP_PASSWORD
- SERVER_IP (likely 217.154.252.167)


---

## Access and Credentials

### Service Credentials

**Grafana:**
- URL: http://217.154.252.167:3000
- Username: From .env (GRAFANA_USER)
- Password: From .env (GRAFANA_PASSWORD)
- **No HTTPS** (credentials sent in cleartext over network)

**Prometheus:**
- URL: http://217.154.252.167:9090
- **NO AUTHENTICATION** (wide open!)
- Anyone can access all metrics
- Can modify configuration via API

**PostgreSQL:**
- Direct: 217.154.252.167:5432
- Pooled: 217.154.252.167:6432 (pgpool2)
- Monitoring user: postgres
- Password: In .env file (POSTGRES_PASSWORD_ENCODED)
- Databases: postgres, fandom_tracking, message_analysis

**Redis:**
- URL: 217.154.252.167:6379
- Authentication: None

---

## Dependencies and Integrations

### Critical External Dependencies

**Monitored Database:**
- Self (this server hosts the database being monitored)
- Circular dependency: Monitoring depends on database, database being monitored

**Replication Slave:**
- Destination: 74.208.234.121 (Server 3)
- Type: PostgreSQL streaming replication
- **Server 3 is a database replica!**
- Purpose: Disaster recovery, read replicas

**Load Balancer:**
- Server 3 (74.208.234.121) health checks port 3000
- HAProxy routes team traffic here (primary backend)

**Backup System:**
- pgbackrest (PostgreSQL backup tool)
- Stanza: production
- Archives WAL files for point-in-time recovery

### Outbound Connections

**To Server 2:**
- Prometheus scrapes Server 2 node_exporter (port 9100)
- Prometheus scrapes Server 2 cAdvisor (port 8080)
- Prometheus scrapes Server 2 Prometheus (port 9090)

**To Server 3:**
- Prometheus scrapes HAProxy (port 8404)
- PostgreSQL replicates to Server 3 (continuous WAL streaming)

**To Internet:**
- GitHub (git pulls)
- Docker Hub (image pulls)
- Gmail SMTP (alert emails)

### Inbound Connections

**From Applications:**
- External clients connecting to PostgreSQL (49.144.x.x IPs)
- External client from 103.91.141.239 (long-running transaction)

**From Server 3 Load Balancer:**
- Health checks on Grafana port 3000 every 5 seconds

**From Server 2:**
- pgpool connections from 74.208.113.3

---

## Additional Software and Projects

### Fan-Profiling Project

**Location:** /home/sayad/Fan-Profiling/
**Purpose:** Fan data analytics and profiling (business application)
**Technology:** Python 3.10, PostgreSQL
**Size:** ~41MB + large log file

**Git Repository:** Version controlled
**Python Environment:** virtualenv in venv/

**Files:**
- ETL pipelines (etl_pipeline.py, etl_pipeline_specific_fans.py)
- Database connection (db_connection.py)
- Continuous ETL runner (run_continuous_etl.py)
- Fan profiler (fan_profiler.py)
- Systemd service file (fan-profiling-etl.service)
- nohup.out (42MB log file - should be cleaned)

**Integration:**
- Connects to local PostgreSQL database
- Processes fan data from fandom_tracking database
- Runs continuously (background ETL jobs)

### VSCode Remote Server

**Purpose:** Remote development via Visual Studio Code
**Versions:** 3 stable versions installed
**Location:** ~/.vscode-server/
**User:** sayad
**Impact:** Enables remote code editing on this server

---


---

## Comparison: Server 1 vs Server 2

| Aspect | Server 1 | Server 2 |
|--------|----------|----------|
| **Role** | Multi-purpose (DB + Monitoring) | Monitoring only |
| **CPU** | 12 cores | 4 cores |
| **RAM** | 24 GB | 7.7 GB |
| **Disk** | 698 GB | 233 GB |
| **Security** | NOT hardened | Fully hardened |
| **SSH** | Password enabled | Key-only |
| **fail2ban** | Not installed | Active, blocking attacks |
| **Prometheus Auth** | None (open) | Password protected |
| **Grafana HTTPS** | No | Capable (cert created) |
| **User Access** | Users | root (full access) |
| **Critical Services** | PostgreSQL, pgpool2, Redis | None (monitoring only) |
| **Risk Level** | **HIGH** | **LOW** |
| **Recovery Priority** | **CRITICAL** | **HIGH** |

---

## Recovery Impact Assessment

### If Server 1 Fails

**Immediate Impact:**
- **Production database OFFLINE** (all applications fail)
- Grafana monitoring OFFLINE (team blind)
- Prometheus data collection STOPS
- Fan-Profiling analytics STOPS
- Redis cache LOST (application sessions invalidated)
- pgpool2 connection pooling UNAVAILABLE

**Cascade Effects:**
- Applications cannot reach database → User-facing downtime
- Monitoring blind → Cannot see other infrastructure issues
- No alerts firing → Team unaware of problems
- Server 2 and Server 3 continue functioning but serve no production traffic

**Recovery Complexity:**
- Must restore PostgreSQL database (potentially terabytes)
- Must restore monitoring configuration
- Must restore application code (Fan-Profiling)
- Must reconfigure replication to Server 3
- Must restore pgpool2 configuration
- Estimated RTO: **4-6 hours** (complex multi-service recovery)


### Mitigation Strategies

**Current Mitigations:**
- Load balancer routes to Server 2 Grafana (monitoring continues for team)
- PostgreSQL replication to Server 3 (database can be promoted)
- Monitoring-System in git (can redeploy)

---

## Known Issues Requiring Attention

**Immediate:**
1. Grafana showing "unhealthy" status (investigate health check)
2. Prometheus showing "unhealthy" status (investigate health check)
3. postgres_exporter running BOTH as container AND system service (duplication)
4. Redis exposed publicly without authentication (critical security risk)
5. No fail2ban protection (under constant attack)

**Configuration:**
6. Uncommitted git changes (config drift)
7. .env file permissions too open (664 instead of 600)
8. GF_SERVER_ROOT_URL points to wrong URL for Server 1
9. Orphaned Docker volumes wasting space


---

## Quick Reference Commands

**Note:** Many commands require root/sudo access that

**Check Monitoring Services:**
```bash
cd ~/Monitoring-System
docker-compose ps
```

**Check Database Status:**
```bash
# Requires postgres user or root
sudo systemctl status postgresql
sudo systemctl status pgpool2
```

**View Logs:**
```bash
docker-compose logs -f
journalctl -u postgresql -f
```

**Access Grafana:**
- http://217.154.252.167:3000

**Access Prometheus:**
- http://217.154.252.167:9090 (no auth required - security risk!)

---

**Document Status:** COMPLETE (with access limitations)
**Security Status:** NEEDS IMMEDIATE ATTENTION
**Next Actions:** Security hardening, service separation, access management

---
