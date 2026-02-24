# Server 2 Complete Infrastructure Documentation

**Server Name:** Analysis Server (Server 2)
**IP Address:** 74.208.113.3
**Role:** Backup Monitoring, Analysis Workloads, Hardened Security Reference
**Status:** Production - Fully Hardened
**Last Updated:** October 23, 2025

---

## Table of Contents

1. [Hardware and System Specifications](#hardware-and-system-specifications)
2. [Operating System Configuration](#operating-system-configuration)
3. [Network Configuration](#network-configuration)
4. [Security Configuration](#security-configuration)
5. [Docker Infrastructure](#docker-infrastructure)
6. [Monitoring Services](#monitoring-services)
7. [Data Storage and Volumes](#data-storage-and-volumes)
8. [Configuration Files Inventory](#configuration-files-inventory)
9. [Access and Credentials](#access-and-credentials)
10. [Dependencies and External Connections](#dependencies-and-external-connections)
11. [Maintenance and Operations](#maintenance-and-operations)
12. [Recovery Procedures](#recovery-procedures)

---

## Hardware and System Specifications

### Physical/Virtual Server

### Hardware Resources

**CPU:**
- Model: AMD EPYC-Milan Processor
- Cores: 4 (2 threads per core)
- Architecture: x86_64
- Virtualization: Full virtualization

**Memory:**
- Total RAM: 7.7 GB
- Current Usage: 860 MB (11%)
- Available: 6.6 GB

**Storage:**
- Total Disk: 233 GB (/dev/vda1)
- Used: 57 GB (25%)
- Available: 177 GB
- Filesystem: ext4
- Boot Partition: 105 MB (/dev/vda15, EFI)

### System Performance Metrics

**Load Average:** 0.01 (very low, healthy)
**Processes:** 155 running
**Uptime:** [Current session - check with `uptime`]
**System Restart Required:** Yes (noted at login)

---

## Operating System Configuration

### OS Details

**Distribution:**
- Name: Ubuntu Server
- Version: 22.04.5 LTS (Jammy Jellyfish)
- Kernel: 5.15.0-152-generic
- Architecture: x86_64

**System Updates:**
- Available updates: 17 standard, 1 ESM security
- Upgrade available: 24.04.3 LTS (not applied)
- Last upgrade: [To be documented]

**Critical System Services:**
- systemd (init system)
- systemd-resolved (DNS resolution)
- systemd-networkd (network management)
- journald (logging)
- cron (scheduled tasks)

### Hostname Configuration

**Hostname:** ubuntu (default)
**FQDN:** Not configured
**Hosts file:** Default configuration

**Issue noted:** "unable to resolve host ubuntu" warnings in sudo commands
**Resolution needed:** Add entry to /etc/hosts
```
127.0.0.1 ubuntu
```

---

## Network Configuration

### Network Interfaces

**Primary Interface: ens6**
- Type: Ethernet (BROADCAST, MULTICAST, UP)
- MAC Address: 02:01:39:3c:48:74
- IP Address: 74.208.113.3/32
- Metric: 100
- State: UP
- MTU: 1500
- IPv6: fe80::1:39ff:fe3c:4874/64 (link-local)

**Loopback Interface: lo**
- IP Address: 127.0.0.1/8
- IPv6: ::1/128
- State: UP

**Virtual Bridge: virbr0**
- IP Address: 192.168.122.1/24
- State: DOWN (no carrier)
- Purpose: libvirt virtual machine networking (not in use)

**Docker Bridge: docker0**
- IP Address: 172.17.0.1/16
- State: DOWN (no carrier)
- Purpose: Default Docker bridge network (not used by monitoring stack)

**Docker Custom Bridge: br-414fe0795ae5**
- IP Address: 172.18.0.1/16
- State: UP
- Purpose: Monitoring stack network ("postgres_monitoring")
- Connected containers: 7 veth pairs (one per container)

### Port Bindings (Listening Services)

| Port | Protocol | Service | Container/Process | Public/Private |
|------|----------|---------|-------------------|----------------|
| 22 | TCP | SSH | sshd (system) | Public (0.0.0.0) |
| 53 | TCP/UDP | DNS | dnsmasq (system) | Private (127.0.0.53, 192.168.122.1) |
| 3000 | TCP | Grafana | docker-proxy → grafana | Public (0.0.0.0) |
| 3100 | TCP | Loki | docker-proxy → loki | Public (0.0.0.0) |
| 8080 | TCP | cAdvisor | docker-proxy → cadvisor | Public (0.0.0.0) |
| 9090 | TCP | Prometheus | docker-proxy → prometheus | Public (0.0.0.0) |
| 9100 | TCP | Node Exporter | docker-proxy → node_exporter | Public (0.0.0.0) |
| 9187 | TCP | PostgreSQL Exporter | docker-proxy → postgres_exporter | Public (0.0.0.0) |
| 43691 | TCP | containerd | containerd (system) | Private (127.0.0.1) |

### DNS Configuration

**System DNS Resolver:**
- Service: systemd-resolved
- Listening: 127.0.0.53:53
- Stub listener: Active

**libvirt DNS:**
- Service: dnsmasq (for virtual machines)
- Listening: 192.168.122.1:53
- Purpose: VM networking (not actively used)

---

## Security Configuration

### SSH Hardening

**SSH Service:** OpenBSD Secure Shell server
**Status:** Active (running)
**Configuration File:** /etc/ssh/sshd_config

**Security Settings Applied:**
```
PasswordAuthentication no
PubkeyAuthentication yes
PermitRootLogin prohibit-password
UsePAM no
```

**SSH Access Method:**
- Key-based authentication ONLY
- Password authentication DISABLED
- Root login allowed ONLY with SSH keys

**Authorized Keys:**
- Location: /root/.ssh/authorized_keys
- Key type: ED25519
- Key comment: server2-access
- Permissions: 600 (root:root)

**SSH Client Configuration (for easy access):**
```
Host analysis_server
    HostName 74.208.113.3
    User root
    IdentityFile ~/.ssh/server2_ed25519
    IdentitiesOnly yes
```

### Fail2ban Configuration

**Service Status:** Active (running)
**Configuration:** /etc/fail2ban/jail.local

**Active Jails:**
1. **sshd** (SSH protection)
   - Ban time: 86400 seconds (24 hours)
   - Find time: 600 seconds (10 minutes)
   - Max retry: 3 attempts
   - Log path: /var/log/auth.log

2. **grafana** (Grafana login protection)
   - Ban time: 3600 seconds (1 hour)
   - Find time: 300 seconds (5 minutes)
   - Max retry: 5 attempts
   - Log path: /var/lib/docker/containers/*/*-json.log
   - Filter: /etc/fail2ban/filter.d/grafana.conf

**Ban Statistics (Historical):**
- Total SSH attack attempts: 2,347+ per 24 hours
- Total IPs banned: 11 (cumulative)
- Currently banned IPs: 3 (as of last security check)
- Attack success rate: 0%

**Notable Banned IPs:**
- 186.7.30.18
- 165.22.63.142
- 80.94.93.233

### Firewall Configuration (UFW)

**Status:** Active and enabled on system startup
**Default Policy:**
- Incoming: DENY
- Outgoing: ALLOW
- Routed: DENY

**Firewall Rules (23 rules total):**

**Legacy/Unnecessary Rules (should be cleaned up):**
1. Port 5901/TCP - VNC (likely unused, security risk)
2. Port 3001 - Unknown service (should be investigated/removed)
3. Ports 2377, 7946, 4789 - Docker Swarm (unused, should be removed)

**Necessary Rules:**
- Port 22: SSH (from anywhere)
- Port 3000: Grafana (from anywhere + specific rule for Server 3)
- Port 8080: cAdvisor (from anywhere - should restrict)
- Port 9090: Prometheus (from anywhere - should restrict)
- Port 443: HTTPS (from anywhere)

**Specific Allow Rules:**
- Port 3000 from 74.208.234.121 (Load Balancer health checks)

**Security Recommendation:**
- Remove unused ports: 5901, 3001, Docker Swarm ports
- Restrict 8080, 9090, 9100, 9187 to Server 1 only
- Keep 3000 and 443 for general access (protected by fail2ban + auth)

### SSL/TLS Configuration

**Self-Signed Certificate:**
- Location: /etc/ssl/monitoring/
- Certificate: server2.crt (2114 bytes)
- Private Key: server2.key (3272 bytes)
- Ownership: 472:472 (Grafana UID)
- Permissions: 644 (readable)

**Certificate Details:**
- Type: RSA 4096-bit
- Validity: 10 years (3650 days)
- Issued: October 22, 2025
- Expires: October 22, 2035
- Subject: /C=US/ST=State/L=City/O=Fandom/OU=Monitoring/CN=74.208.113.3
- SAN: DNS:server2.fandom.local, DNS:analysis.local, IP:74.208.113.3

**Current Status:**
- Certificate created but not currently used by Grafana
- Grafana running on HTTP (port 3000)
- Can be activated by setting GF_SERVER_PROTOCOL=https in docker-compose.yml

### Security Monitoring

**Automated Security Script:**
- Location: /root/security-check.sh
- Executes: Daily security assessment
- Monitors: Failed logins, banned IPs, service health, disk usage
- Reports: /root/security-reports/ (if configured)

**Cron Jobs:**
- Daily security report: 9:00 UTC (if configured)
- Weekly banned IP summary: Sunday 10:00 UTC (if configured)

---

## Docker Infrastructure

### Docker Installation

**Docker Version:**
- Engine: 27.5.1
- Build: 27.5.1-0ubuntu3~22.04.2
- API Version: [Run `docker version` for full details]

**Docker Compose:**
- Version: 1.29.2
- Type: Standalone (docker-compose with hyphen)

**Docker Configuration:**
- Data root: /var/lib/docker
- Storage driver: overlay2
- Cgroup driver: systemd
- Logging driver: json-file

**Docker Networks:**
- postgres_monitoring (bridge, 172.18.0.0/16)
- docker0 (default bridge, 172.17.0.0/16)

### Docker Volumes

**Active Volumes (Monitoring Stack):**

1. **monitoring-system_prometheus_data**
   - Size: 404 MB
   - Purpose: Prometheus time-series database
   - Retention: 30 days of metrics
   - Critical: YES (metrics history)
   - Backup: Required

2. **monitoring-system_grafana_data**
   - Size: 44 MB
   - Purpose: Grafana database (users, dashboards, settings)
   - Contents: SQLite database, plugins, sessions
   - Critical: MEDIUM (dashboards auto-load from JSON)
   - Backup: Recommended

3. **monitoring-system_loki_data**
   - Size: [To be measured]
   - Purpose: Log aggregation storage
   - Retention: [Check loki config]
   - Critical: LOW (logs are supplementary)
   - Backup: Optional

4. **monitoring-system_alertmanager_data**
   - Size: Minimal
   - Purpose: AlertManager state (service not active)
   - Critical: NO (service disabled)
   - Backup: Not needed

**Orphaned Volumes (can be removed):**
- monitoring_grafana-data (old naming)
- monitoring_grafana_data (duplicate)
- monitoring_prometheus-data (old naming)
- monitoring_prometheus_data (duplicate)

**Cleanup Command (when safe to do):**
```bash
docker volume rm monitoring_grafana-data monitoring_grafana_data monitoring_prometheus-data monitoring_prometheus_data
```

---

## Monitoring Services

### Service: Grafana

**Container Details:**
- Container Name: grafana
- Image: grafana/grafana:latest
- Image Version: [Run `docker inspect grafana | grep Image` for exact version]
- Status: Up 3 hours (unhealthy)
- Health: Unhealthy (investigate)

**Port Mapping:**
- Host Port: 3000
- Container Port: 3000
- Protocol: TCP
- Binding: 0.0.0.0 (all interfaces)

**Volumes Mounted:**
- grafana_data → /var/lib/grafana (persistent data)
- ./grafana-provisioning → /etc/grafana/provisioning (auto-config)
- ./dashboards → /var/lib/grafana/dashboards (dashboard JSON files)
- /etc/ssl/monitoring/server2.crt → /etc/ssl/monitoring/server2.crt (SSL cert, if HTTPS enabled)
- /etc/ssl/monitoring/server2.key → /etc/ssl/monitoring/server2.key (SSL key, if HTTPS enabled)

**Environment Variables (from .env):**
- GF_SECURITY_ADMIN_USER: admin
- GF_SECURITY_ADMIN_PASSWORD: [REDACTED - See .env file]
- GF_SERVER_ROOT_URL: http://217.154.252.167:3000 (should be updated to Server 2 IP)
- GF_SERVER_DOMAIN: 217.154.252.167 (should be updated)
- GF_SMTP_ENABLED: true
- GF_SMTP_HOST: smtp.gmail.com:587
- GF_SMTP_USER: [From .env]
- GF_SMTP_PASSWORD: [From .env]
- GF_SERVER_PROTOCOL: https (if configured)
- GF_SERVER_CERT_FILE: /etc/ssl/monitoring/server2.crt (if HTTPS)
- GF_SERVER_CERT_KEY: /etc/ssl/monitoring/server2.key (if HTTPS)

**Restart Policy:** always
**Network:** postgres_monitoring (custom bridge)

**Health Check:**
- Command: curl -f http://localhost:3000/api/health
- Interval: 30 seconds
- Timeout: 10 seconds
- Retries: 3
- **Current Status: Unhealthy** (needs investigation)

**Dashboards Provisioned:**
- all-servers-monitoring-v2.json
- infrastructure-ha-dashboard.json
- postgres-dashboard.json
- security-monitoring-dashboard.json
- unified-infrastructure-dashboard.json

**Data Sources Provisioned:**
- Prometheus (http://prometheus:9090)
- Loki (http://loki:3100)

---

### Service: Prometheus

**Container Details:**
- Container Name: prometheus
- Image: prom/prometheus:latest
- Status: Up 3 hours (unhealthy)
- Health: Unhealthy (needs investigation)

**Port Mapping:**
- Host Port: 9090
- Container Port: 9090
- Protocol: TCP
- Binding: 0.0.0.0

**Volumes Mounted:**
- ./config/prometheus → /etc/prometheus (configuration)
- prometheus_data → /prometheus (time-series data)

**Command Line Arguments:**
```
--config.file=/etc/prometheus/prometheus.yml
--storage.tsdb.path=/prometheus
--storage.tsdb.retention.time=30d
--web.console.libraries=/usr/share/prometheus/console_libraries
--web.console.templates=/usr/share/prometheus/consoles
--web.enable-lifecycle
--web.enable-admin-api
--web.config.file=/etc/prometheus/web-config.yml
```

**Configuration:**
- Scrape interval: 15 seconds
- Evaluation interval: 15 seconds
- Retention: 30 days
- External labels: monitor='fandom-postgres', environment='production'

**Authentication:**
- Type: HTTP Basic Auth
- Method: bcrypt hashed password
- Username: admin
- Password hash: Stored in config/prometheus/web-config.yml
- Password file: config/prometheus/.htpasswd

**Scrape Targets:**
- postgresql (postgres_exporter:9187) - instance='primary'
- prometheus (localhost:9090) - self-monitoring
- node (217.154.252.167:9100, node_exporter:9100) - instance='server1', 'local-server'
- cadvisor (cadvisor:8080) - instance='monitoring-host'
- server2-prometheus (74.208.113.3:9090) - federation target

**Alert Rules:**
- File: /etc/prometheus/alerts.yml
- Groups: postgresql_critical, postgresql_warnings, postgresql_info, container_monitoring
- Total rules: ~15 alert rules

**Recording Rules:**
- File: /etc/prometheus/recording-rules.yml
- Pre-computed metrics for dashboard performance

**Restart Policy:** always
**Network:** postgres_monitoring
**User:** root (runs as root for file permissions)

---

### Service: PostgreSQL Exporter

**Container Details:**
- Container Name: postgres_exporter
- Image: quay.io/prometheuscommunity/postgres-exporter:latest
- Status: Up 3 hours (healthy)

**Port Mapping:**
- Host Port: 9187
- Container Port: 9187

**Environment Variables:**
- DATA_SOURCE_NAME: postgresql://postgres:${POSTGRES_PASSWORD_ENCODED}@${POSTGRES_HOST}:${POSTGRES_PORT}/postgres?sslmode=disable
- PG_EXPORTER_EXTEND_QUERY_PATH: /etc/postgres_exporter/queries.yaml

**Monitored Database:**
- Host: 217.154.252.167 (from .env: POSTGRES_HOST)
- Port: 6432 (from .env: POSTGRES_PORT)
- User: postgres
- Password: Stored in .env (URL-encoded)
- Databases: postgres, fandom_tracking

**Custom Queries:**
- File: config/postgres-exporter/queries.yaml
- Queries: Top queries, slow query count, connections by database, query stats, table bloat

**Health Check:** wget --spider http://localhost:9187/metrics
**Restart Policy:** always

---

### Service: cAdvisor

**Container Details:**
- Container Name: cadvisor
- Image: gcr.io/cadvisor/cadvisor:v0.47.0
- Status: Up 3 hours (healthy)
- Privileged: true (required for container monitoring)

**Port Mapping:**
- Host Port: 8080
- Container Port: 8080

**Volumes Mounted (Host Monitoring):**
- /:/rootfs:ro (read-only root filesystem access)
- /var/run:/var/run:rw (Docker socket access)
- /sys:/sys:ro (system information)
- /var/lib/docker/:/var/lib/docker:ro (Docker data)
- /dev/disk/:/dev/disk:ro (disk information)

**Command Line Options:**
```
--docker_only=true
--store_container_labels=false
--disable_metrics=percpu,referenced_memory,cpu_topology,resctrl,hugetlb
--housekeeping_interval=10s
--docker=unix:///var/run/docker.sock
```

**Purpose:** Monitors all Docker containers on Server 2
- Collects CPU, memory, network, disk I/O metrics
- Exposes metrics for Prometheus scraping
- Provides container-level visibility

**Health Check:** wget --spider http://localhost:8080/healthz

---

### Service: Loki

**Container Details:**
- Container Name: loki
- Image: grafana/loki:latest
- Status: Up 3 hours

**Port Mapping:**
- Host Port: 3100
- Container Port: 3100

**Volumes:**
- ./config/loki/loki.yml → /etc/loki/local-config.yaml
- loki_data → /loki

**Configuration File:** config/loki/loki.yml
**Purpose:** Log aggregation and storage
**Retention:** [Check loki.yml for retention policy]

---

### Service: Promtail

**Container Details:**
- Container Name: promtail
- Image: grafana/promtail:latest
- Status: Up 3 hours
- User: root (required for log file access)

**Volumes:**
- ./config/loki/promtail.yml → /etc/promtail/config.yml
- /var/log:/var/log:ro (system logs)
- /var/lib/docker/containers:/var/lib/docker/containers:ro (container logs)
- /var/run/docker.sock:/var/run/docker.sock:ro (Docker API)

**Purpose:**
- Collects logs from Docker containers
- Collects system logs from /var/log
- Ships logs to Loki for storage and querying

**Configuration:** config/loki/promtail.yml

---

### Service: Node Exporter

**Container Details:**
- Container Name: node_exporter
- Image: prom/node-exporter:latest
- Status: Up 3 hours

**Port Mapping:**
- Host Port: 9100
- Container Port: 9100

**Volumes (System Metrics Access):**
- /proc:/host/proc:ro
- /sys:/host/sys:ro
- /:/rootfs:ro

**Command Line Options:**
```
--path.procfs=/host/proc
--path.rootfs=/rootfs
--path.sysfs=/host/sys
--collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc)($$|/)
```

**Purpose:** Exposes system-level metrics
- CPU usage, load average
- Memory utilization
- Disk space and I/O
- Network statistics
- System temperature, fan speeds, etc.

---

## Data Storage and Volumes

### Volume Details

**prometheus_data (404 MB):**
- Mount point in container: /prometheus
- Data type: Time-series database (chunks, WAL, indexes)
- Growth rate: ~13-15 MB per day (estimated)
- Retention policy: 30 days (automatic cleanup)
- Backup priority: HIGH (historical metrics)
- Backup frequency: Daily

**grafana_data (44 MB):**
- Mount point in container: /var/lib/grafana
- Data type: SQLite database, user sessions, plugins
- Contents:
  - grafana.db (users, organizations, preferences)
  - dashboards/ (if saved manually, auto-provisioned are in repo)
  - plugins/ (installed Grafana plugins)
  - sessions/ (user session data)
- Growth rate: Minimal (~1-2 MB per month)
- Backup priority: MEDIUM (dashboards in git, users can be recreated)
- Backup frequency: Weekly

**loki_data:**
- Mount point in container: /loki
- Data type: Compressed logs, indexes
- Retention: [Check config/loki/loki.yml]
- Growth rate: Depends on log volume
- Backup priority: LOW (logs are supplementary)
- Backup frequency: Optional

**alertmanager_data:**
- Purpose: AlertManager notification state
- Status: Service not running (volume unused)
- Backup priority: NONE

---

## Configuration Files Inventory

### Docker Compose Configuration

**File:** ~/Monitoring-System/docker-compose.yml
**Size:** 7097 bytes
**Last Modified:** October 23, 2025
**Backup:** docker-compose.yml.backup-20251020 exists

**Services Defined:**
1. postgres_exporter
2. prometheus
3. grafana
4. loki
5. promtail
6. cadvisor
7. node_exporter

**Volumes Defined:**
- prometheus_data (local driver)
- grafana_data (local driver)
- alertmanager_data (local driver)
- loki_data (local driver)

**Networks Defined:**
- postgres_monitoring (bridge driver)

**Version:** 3.x format (compatible with docker-compose 1.29.2)

### Prometheus Configuration

**Directory:** ~/Monitoring-System/config/prometheus/

**Files:**

1. **prometheus.yml** (main configuration)
   - Scrape configs (what to monitor)
   - Global settings (intervals, labels)
   - Rule file references
   - AlertManager config (commented out)

2. **alerts.yml** (alert rules)
   - Critical alerts: PostgreSQL down, connection exhaustion, transaction wraparound
   - Warning alerts: High connections, slow queries, low cache hit, deadlocks, bloat
   - Info alerts: Frequent checkpoints, rapid database growth
   - Container alerts: Container down, high CPU/memory

3. **recording-rules.yml** (pre-computed metrics)
   - Connection usage ratios
   - Cache hit ratios
   - Transaction rates
   - Query performance metrics

4. **web-config.yml** (authentication)
   - Basic auth configuration
   - bcrypt password hash
   - Single user: admin

5. **.htpasswd** (password file)
   - Format: username:bcrypt_hash
   - Used by web-config.yml
   - Permissions: 600

### PostgreSQL Exporter Configuration

**Directory:** ~/Monitoring-System/config/postgres-exporter/

**Files:**

1. **queries.yaml** (custom metrics)
   - pg_stat_statements_top_queries (top 50 queries by execution time)
   - pg_slow_query_count_by_db (slow queries per database)
   - pg_connections_by_database (connection states per DB)
   - pg_database_query_stats (query performance statistics)
   - pg_table_bloat_by_database (table bloat metrics)

2. **queries.yaml.backup** (backup copy)

### Loki Configuration

**Directory:** ~/Monitoring-System/config/loki/

**Files:**

1. **loki.yml** (Loki server config)
   - Storage configuration
   - Retention policies
   - Limits configuration

2. **promtail.yml** (log collection config)
   - Which logs to collect
   - Label extraction rules
   - Loki server endpoint

### Grafana Provisioning

**Directory:** ~/Monitoring-System/grafana-provisioning/

**Structure:**

1. **datasources/prometheus.yml**
   - Auto-configures Prometheus datasource
   - URL: http://prometheus:9090
   - Default: true
   - Editable: true

2. **datasources/loki.yml**
   - Auto-configures Loki datasource
   - URL: http://loki:3100
   - Default: false

3. **dashboards/dashboard.yml**
   - Auto-loads dashboards from /var/lib/grafana/dashboards
   - Update interval: 10 seconds
   - Allow UI updates: true
   - Disable deletion: false

### Dashboard Files

**Directory:** ~/Monitoring-System/dashboards/

**Files:**

1. **all-servers-monitoring-v2.json** (18.5 KB)
   - Multi-server infrastructure overview
   - Server 1 and Server 2 metrics
   - CPU, Memory, Disk, Container monitoring

2. **infrastructure-ha-dashboard.json** (38.2 KB)
   - High-availability monitoring
   - Failover status
   - Backend health

3. **postgres-dashboard.json** (18.1 KB)
   - PostgreSQL performance monitoring
   - Connection counts, query performance
   - Cache hit ratios, transaction rates

4. **security-monitoring-dashboard.json** (13.5 KB)
   - Security metrics
   - Failed login attempts
   - Connection sources

5. **unified-infrastructure-dashboard.json** (17.6 KB)
   - Unified view of all infrastructure
   - Combined metrics across servers

### Fail2ban Configuration

**Directory:** /etc/fail2ban/

**Files:**

1. **/etc/fail2ban/jail.local** (722 bytes)
   - Custom jail configuration
   - DEFAULT section: Ban times, find times, max retries
   - sshd jail: SSH protection
   - grafana jail: Grafana login protection

2. **/etc/fail2ban/filter.d/grafana.conf** (388 bytes)
   - Custom filter for Grafana login failures
   - Regex patterns for failed authentication
   - Log parsing rules

### SSL Certificates

**Directory:** /etc/ssl/monitoring/

**Files:**

1. **server2.crt** (2114 bytes)
   - Public certificate
   - Permissions: 644
   - Owner: 472:472 (grafana user)

2. **server2.key** (3272 bytes)
   - Private key (RSA 4096-bit)
   - Permissions: 644
   - Owner: 472:472
   - **Security note:** Should be 600 for production

---

## Access and Credentials

### SSH Access

**Primary Access Method:**
- Protocol: SSH (OpenSSH)
- Port: 22
- User: root
- Authentication: ED25519 key only
- Key location (local): ~/.ssh/server2_ed25519
- Key location (server): /root/.ssh/authorized_keys
- SSH alias: analysis_server

**SSH Connection Command:**
```bash
ssh analysis_server
# or
ssh -i ~/.ssh/server2_ed25519 root@74.208.113.3
```

**SSH Key Details:**
- Type: ED25519 (modern, secure algorithm)
- Comment: server2-access
- Public key fingerprint: [Run `ssh-keygen -lf ~/.ssh/server2_ed25519.pub` for fingerprint]

### Service Credentials

**Grafana:**
- URL: http://74.208.113.3:3000 (or https:// if HTTPS enabled)
- Username: admin
- Password: Stored in ~/Monitoring-System/.env (GRAFANA_PASSWORD variable)
- Password strength: 32+ characters, random
- Last rotated: October 20, 2025
- Next rotation: January 20, 2026 (quarterly)

**Prometheus:**
- URL: http://74.208.113.3:9090
- Username: admin
- Password: Stored in config/prometheus/.htpasswd (bcrypt hash)
- Authentication: HTTP Basic Auth
- Last rotated: October 20, 2025

**PostgreSQL (Read-Only Monitoring):**
- Connection string in .env: DATA_SOURCE_NAME
- Host: 217.154.252.167 (POSTGRES_HOST variable)
- Port: 6432 (POSTGRES_PORT variable)
- User: postgres
- Password: URL-encoded in .env (POSTGRES_PASSWORD_ENCODED variable)
- Databases monitored: postgres, fandom_tracking

**SMTP (Email Alerts):**
- Service: Gmail SMTP
- Host: smtp.gmail.com:587
- Username: Stored in .env (SMTP_USER)
- Password: Gmail app-specific password, stored in .env (SMTP_PASSWORD)
- From address: Same as username
- From name: Container Monitoring Alerts

### Environment Variables (.env file)

**File Location:** ~/Monitoring-System/.env
**Permissions:** 600 (rw-------)
**Owner:** root:root
**Size:** 637 bytes

**Variables (values REDACTED):**
```bash
GRAFANA_USER=admin
GRAFANA_PASSWORD=[32-character random string]
POSTGRES_PASSWORD_RAW=[password]
POSTGRES_PASSWORD_ENCODED=[URL-encoded password]
POSTGRES_HOST=217.154.252.167
POSTGRES_PORT=6432
SMTP_USER=alsayedhamdy5566@gmail.com
SMTP_PASSWORD=[Gmail app password]
SERVER_IP=74.208.113.3
```

**Security:**
- File in .gitignore (not committed to repository)
- Template in repository: .env.example
- Must be manually created during deployment

---

## Dependencies and External Connections

### Outbound Dependencies

**PostgreSQL Database (CRITICAL):**
- Destination: 217.154.252.167:6432
- Purpose: Monitoring database performance
- Protocol: PostgreSQL wire protocol
- Frequency: Every 15 seconds
- Impact if unavailable: Metrics collection stops, dashboards show no PostgreSQL data

**Server 1 Node Exporter:**
- Destination: 217.154.252.167:9100
- Purpose: Collect Server 1 system metrics
- Protocol: HTTP
- Frequency: Every 15 seconds (Prometheus scrape)
- Impact if unavailable: No Server 1 system metrics

**GitHub Repository:**
- URL: https://github.com/Fandom-Agency/Monitoring-System
- Purpose: Configuration source, updates, version control
- Protocol: HTTPS (port 443)
- Frequency: As needed (git pull)
- Impact if unavailable: Cannot update configurations

**Docker Hub:**
- URL: https://hub.docker.com
- Purpose: Container image downloads
- Protocol: HTTPS
- Frequency: During updates (docker-compose pull)
- Impact if unavailable: Cannot update container images

**Gmail SMTP:**
- Destination: smtp.gmail.com:587
- Purpose: Email alerts from Grafana
- Protocol: SMTP with STARTTLS
- Frequency: When alerts fire
- Impact if unavailable: No email alerts (dashboards still show alerts)

**Upstream DNS:**
- Destinations: 8.8.8.8, 8.8.4.4, 1.1.1.1
- Purpose: Internet domain resolution
- Protocol: DNS (UDP/TCP port 53)
- Frequency: As needed
- Impact if unavailable: Cannot resolve internet domains

### Inbound Connections

**From Load Balancer (Server 3):**
- Source: 74.208.234.121
- Destination: This server port 3000 (Grafana)
- Purpose: Health checks, traffic routing
- Frequency: Every 5 seconds (health checks)
- Protocol: HTTP or HTTPS
- Firewall rule: Explicitly allowed (rule #11)

**From Server 1 Prometheus:**
- Source: 217.154.252.167
- Destination: Ports 9100, 8080 (node_exporter, cAdvisor)
- Purpose: Metrics scraping for multi-server monitoring
- Frequency: Every 15 seconds
- Protocol: HTTP

**From Team Members:**
- Source: Various IPs (worldwide)
- Destination: Ports 3000, 9090, 8080 (various services)
- Purpose: Direct access to monitoring services
- Frequency: As needed
- Security: Protected by authentication + fail2ban

---

## Maintenance and Operations

### Daily Operations

**Automated Tasks:**
- fail2ban monitoring (continuous)
- Health checks for Docker containers (every 30 seconds)
- Prometheus metrics scraping (every 15 seconds)
- Log collection via Promtail (continuous)
- Security check script: 9:00 UTC (if cron configured)

**Manual Checks (Recommended):**
```bash
# Check service health
docker-compose ps

# Check fail2ban status
sudo fail2ban-client status sshd

# Check disk space
df -h

# Check recent failed login attempts
sudo grep "Failed password" /var/log/auth.log | tail -20
```

### Weekly Operations

**Review Security:**
```bash
# Run security check
~/security-check.sh

# Review banned IPs
sudo fail2ban-client status sshd

# Check for system updates
apt list --upgradable
```

**Review Metrics:**
- Check Grafana dashboards for anomalies
- Review alert history in Prometheus
- Check for any service restarts

### Monthly Operations

**Password Rotation:**
- Grafana admin password (if policy requires)
- Review and rotate service accounts as needed

**System Updates:**
```bash
sudo apt update
sudo apt upgrade -y

# Update Docker containers
cd ~/Monitoring-System
docker-compose pull
docker-compose up -d
```

**Backup Verification:**
- Test latest backup can be restored
- Verify backup size is reasonable
- Check backup storage space

### Logs and Troubleshooting

**Docker Logs:**
```bash
# All services
docker-compose logs

# Specific service
docker-compose logs grafana
docker-compose logs prometheus

# Follow logs in real-time
docker-compose logs -f

# Last 50 lines
docker-compose logs --tail 50
```

**System Logs:**
```bash
# SSH authentication logs
sudo tail -100 /var/log/auth.log

# fail2ban logs
sudo tail -100 /var/log/fail2ban.log

# System journal
sudo journalctl -xe

# Docker service logs
sudo journalctl -u docker
```

---

## Recovery Procedures

### Quick Service Recovery

**If Grafana becomes unhealthy:**
```bash
cd ~/Monitoring-System
docker-compose restart grafana

# If that doesn't work
docker-compose stop grafana
docker-compose up -d grafana

# Check logs for errors
docker-compose logs grafana
```

**If Prometheus becomes unhealthy:**
```bash
# Check configuration is valid
docker-compose exec prometheus promtool check config /etc/prometheus/prometheus.yml

# Restart if config is valid
docker-compose restart prometheus
```

**If all services fail:**
```bash
# Full restart
docker-compose down
docker-compose up -d

# Check what failed
docker-compose ps
docker-compose logs
```

### Data Recovery

**Restore Prometheus Data from Backup:**
```bash
# Stop Prometheus
docker-compose stop prometheus

# Restore volume from backup
docker run --rm \
  -v monitoring-system_prometheus_data:/data \
  -v /backup:/backup \
  ubuntu \
  tar xzf /backup/prometheus-data-YYYYMMDD.tar.gz -C /data

# Restart
docker-compose up -d prometheus
```

**Restore Grafana Data:**
```bash
docker-compose stop grafana

docker run --rm \
  -v monitoring-system_grafana_data:/data \
  -v /backup:/backup \
  ubuntu \
  tar xzf /backup/grafana-data-YYYYMMDD.tar.gz -C /data

docker-compose up -d grafana
```

### Complete Server Rebuild

**Prerequisites:**
- New Ubuntu 22.04 server
- Root access or sudo access
- SSH key pair
- Backup of .env file
- Access to GitHub repository

**Rebuild Steps:** (See separate rebuild procedure document)

**Estimated Time:** 90 minutes

**Data Loss:** Depends on backup age (0 if recent backup)

---

## Integration Points

### Integrated With

**Server 1 Prometheus (Primary Monitoring):**
- Server 1 scrapes this server's node_exporter (port 9100)
- Server 1 scrapes this server's cAdvisor (port 8080)
- Server 1 can scrape this server's Prometheus (port 9090) for federation
- Purpose: Centralized monitoring of all servers

**Server 3 Load Balancer:**
- HAProxy health checks on port 3000 every 5 seconds
- Grafana serves as backup backend
- Activated when Server 1 fails
- Connection: HTTP (internal network)

**External PostgreSQL Database:**
- This server monitors database at 217.154.252.167:6432
- Bi-directional dependency (server monitors DB, DB hosts data)

### Service Mesh (Container Communication)

**On postgres_monitoring network (172.18.0.0/16):**

```
grafana (172.18.0.x) → prometheus:9090 (queries metrics)
grafana (172.18.0.x) → loki:3100 (queries logs)
prometheus (172.18.0.x) → postgres_exporter:9187 (scrapes DB metrics)
prometheus (172.18.0.x) → cadvisor:8080 (scrapes container metrics)
prometheus (172.18.0.x) → node_exporter:9100 (scrapes system metrics)
promtail (172.18.0.x) → loki:3100 (ships logs)
```

**All inter-container communication uses Docker internal DNS resolution.**

---

## Additional Software and Tools

### Development Tools

**Python:**
- Version: 3.10.12
- Location: /usr/bin/python3
- Virtual environments: Fan-Profiling/venv/
- Purpose: Fan analytics project (separate from monitoring)

**Git:**
- Version: [Run `git --version`]
- Location: /usr/bin/git
- Configured repositories:
  - ~/Monitoring-System/ (monitoring infrastructure)
  - ~/Fan-Profiling/ (fan analytics project)

**Node.js:** Not installed
**npm:** Not installed

**VSCode Server:**
- Remote development server for VSCode IDE
- Versions installed: 3 stable versions
- Location: ~/.vscode-server/
- Disk usage: ~500MB-1GB
- Purpose: Remote code editing via VSCode
- Can be removed if not actively used

### Additional Projects on Server

**Fan-Profiling Project:**
- Location: ~/Fan-Profiling/
- Purpose: Fan data analytics and profiling (separate business logic)
- Technology: Python, PostgreSQL
- Size: ~90MB (excluding venv)
- Git repository: Has .git directory (version controlled)
- Files:
  - Python ETL pipelines (etl_pipeline.py, fan_profiler.py)
  - Database connection module (db_connection.py)
  - SQL schemas and queries
  - Configuration (config.py)
  - Virtual environment (venv/)
  - Log file: nohup.out (92MB - should be cleaned)

**Note:** This is a separate application using the same server. Not part of monitoring infrastructure but important to document for complete server inventory.

**Virtual Machine Files (WARNING - Large):**
- win10.qcow2: 42GB (QEMU/KVM Windows 10 virtual machine disk)
- windows10.iso: 6GB (Windows installation media)
- Total: 48GB of disk space (21% of total disk!)
- Status: Likely not actively used
- **Recommendation:** Move to dedicated storage or remove to free space

### Backup Directories

**monitoring-backup/**
- Purpose: Old backup of monitoring configuration (October 6, 2025)
- Contents:
  - docker-compose.yml (backup)
  - grafana/ directory (provisioning backups)
  - prometheus/ directory (config backups)
- Size: Minimal (<10MB)
- Status: Point-in-time backup, can be archived

---

## Root Directory File Inventory

### Configuration Files in /root

**Environment Files:**

1. **~/Monitoring-System/.env** (637 bytes)
   - Main secrets file for monitoring stack
   - Contains: Database passwords, Grafana password, SMTP credentials
   - Permissions: 600 (secure)

2. **~/.env** (175 bytes)
   - HTTPS configuration variables only
   - Contains: GF_SERVER_PROTOCOL, cert file paths
   - Note: Likely redundant with docker-compose.yml config

**Scripts:**

1. **~/security-check.sh** (1126 bytes)
   - Executable: Yes (755 permissions)
   - Purpose: Daily security monitoring report
   - Output: SSH failures, fail2ban status, banned IPs, Docker status, disk usage
   - Created: October 20, 2025
   - Scheduled: Should be in cron (currently not - needs setup)

**SSH Configuration:**

1. **~/.ssh/authorized_keys** (96 bytes)
   - Your public SSH key for access
   - Permissions: 600
   - Single key entry (ED25519)

2. **~/.ssh/id_ed25519** (419 bytes)
   - Private key (generated on this server)
   - Purpose: [To be determined - may be for git or inter-server communication]
   - Permissions: 600

3. **~/.ssh/id_ed25519.pub** (108 bytes)
   - Corresponding public key

4. **~/.ssh/known_hosts** (978 bytes)
   - Known SSH host fingerprints
   - Servers this machine has connected to

**Shell Configuration:**

1. **~/.bashrc** (3106 bytes)
   - Bash shell configuration
   - Aliases, environment variables, prompt customization

2. **~/.bash_history** (23628 bytes)
   - Command history
   - Contains record of all commands executed
   - Review for sensitive data exposure

3. **~/.profile** (161 bytes)
   - Login shell configuration

**Cache and Runtime:**

1. **~/.cache/** - Application cache data
2. **~/.config/** - Application configurations
3. **~/.docker/** - Docker CLI configuration
4. **~/.local/** - User-local application data
5. **~/.dotnet/** - .NET runtime (if installed)

---

## Disk Space Analysis

### Large Files and Directories

**Top Disk Space Consumers:**

1. **win10.qcow2** - 42.3 GB
   - Type: QEMU virtual machine disk image
   - Purpose: Windows 10 virtual machine
   - Status: Likely unused for monitoring
   - **Recommendation:** REMOVE or move to separate storage
   - **Impact:** Would free 18% of total disk!

2. **windows10.iso** - 6.1 GB
   - Type: Windows installation media
   - Purpose: VM installation
   - Status: No longer needed (VM already installed)
   - **Recommendation:** REMOVE
   - **Impact:** Would free 3% of total disk

3. **/var/lib/docker/** - [Check with `sudo du -sh /var/lib/docker`]
   - Docker images, containers, volumes
   - Expected: 5-10 GB
   - Normal and necessary

4. **Fan-Profiling nohup.out** - 92 MB
   - Type: Log file from background process
   - Status: Can be safely deleted or archived
   - **Recommendation:** Delete or truncate

**Total Reclaimable Space:** ~48+ GB (20% of disk!)

**Critical for Server Health:**
- Current usage: 57GB / 233GB (25%)
- After cleanup: ~9GB / 233GB (4%)
- Recommendation: Execute cleanup to prevent future disk space issues

---

## System Services (Non-Docker)

### Systemd Services Enabled

**Docker:**
- Service: docker.service
- Status: enabled and running
- Socket: docker.socket (enabled)
- Purpose: Container runtime

**fail2ban:**
- Service: fail2ban.service
- Status: enabled and running
- Configuration: /etc/fail2ban/
- Purpose: Intrusion prevention

**SSH:**
- Service: ssh.service
- Status: enabled and running
- Socket: ssh.socket (disabled but enabled)
- Port: 22
- Purpose: Remote access

**Others (System Critical):**
- systemd-resolved (DNS)
- systemd-networkd (Networking)
- systemd-journald (Logging)
- cron (Scheduled tasks)

---

## Change Log

| Date | Change | Performed By | Impact |
|------|--------|--------------|--------|
| 2025-10-20 | SSH hardening implemented | Security team | Password auth disabled |
| 2025-10-20 | fail2ban configured | Security team | Attack prevention active |
| 2025-10-20 | Passwords rotated | Security team | All credentials changed |
| 2025-10-20 | Prometheus auth added | Security team | Service secured |
| 2025-10-22 | SSL certificates generated | Infrastructure team | HTTPS capability added |
| 2025-10-23 | Load balancer integration | Infrastructure team | Backup backend configured |

---

## Verification Checklist

**Use this checklist to verify Server 2 is fully operational:**

- [ ] Can SSH using key: `ssh analysis_server`
- [ ] Cannot SSH with password (properly denied)
- [ ] fail2ban is running: `sudo systemctl status fail2ban`
- [ ] All Docker containers running: `docker-compose ps` shows all "Up"
- [ ] Grafana accessible: http://74.208.113.3:3000
- [ ] Prometheus accessible: http://74.208.113.3:9090 (requires auth)
- [ ] Metrics being collected: `curl http://localhost:9187/metrics | grep pg_up` shows 1
- [ ] Firewall active: `sudo ufw status` shows "active"
- [ ] Load balancer can reach Grafana: Check Server 3 HAProxy stats
- [ ] .env file exists and secured: `ls -la .env` shows 600 permissions
- [ ] Security script exists: `ls -la ~/security-check.sh`

---

## Quick Reference

**Server Access:**
```bash
ssh analysis_server
```

**Check Service Health:**
```bash
cd ~/Monitoring-System && docker-compose ps
```

**View Logs:**
```bash
docker-compose logs -f
```

**Restart All Services:**
```bash
docker-compose restart
```

**Check Security Status:**
```bash
~/security-check.sh
sudo fail2ban-client status sshd
```

**Update System:**
```bash
sudo apt update && sudo apt upgrade -y
docker-compose pull && docker-compose up -d
```
