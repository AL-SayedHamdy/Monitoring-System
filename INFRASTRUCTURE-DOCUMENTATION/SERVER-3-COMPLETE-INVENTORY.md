# Server 3 Complete Infrastructure Documentation

**Server Name:** Staging Server + Load Balancer
**IP Address:** 74.208.234.121
**Role:** HAProxy Load Balancer, Local DNS (dnsmasq), PostgreSQL Replication Replica (Staging)
**Status:** Production - Staging Environment
**Security Status:** HARDENED (Server 2 Standard Applied)
**Last Updated:** November 19, 2025

---

## Table of Contents

1. [Hardware and System Specifications](#hardware-and-system-specifications)
2. [Operating System Configuration](#operating-system-configuration)
3. [Network Configuration](#network-configuration)
4. [Security Configuration](#security-configuration)
5. [Production Database Services](#production-database-services)
6. [Load Balancer Services](#load-balancer-services)
7. [DNS Services](#dns-services)
8. [Data Storage and Disk Usage](#data-storage-and-disk-usage)
9. [Configuration Files](#configuration-files)
10. [Access and Credentials](#access-and-credentials)
11. [Automated Maintenance](#automated-maintenance)
12. [Backup and Recovery](#backup-and-recovery)

---

## Hardware and System Specifications

### Hardware Resources

**CPU:**
- Model: AMD EPYC-Milan Processor
- Cores: 4 (2 threads per core)
- Architecture: x86_64

**Memory:**
- Total RAM: 7.7 GB
- Current Usage: ~500 MB
- Available: 6.7 GB
- Swap: 8.0 GB

**Storage:**
- Total Disk: 233 GB
- Used: 197 GB (85%)
- Available: 37 GB

### System Performance

**Load Average:** Low
**Processes:** ~245 running
**Memory Usage:** ~7% (healthy)
**Swap Usage:** Minimal
**Disk I/O:** Moderate (PostgreSQL replication)

---

## Operating System Configuration

### OS Details

**Distribution:**
- Name: Ubuntu Server
- Version: 22.04.5 LTS (Jammy Jellyfish)
- Kernel: 5.15.0-152-generic
- Architecture: x86_64

**Hostname:** ubuntu

**System Services:**
- Automatic security updates: Enabled
- fail2ban: Active
- UFW Firewall: Active and enabled

---

## Network Configuration

### Network Interfaces

**Primary Interface: ens6**
- IP Address: 74.208.234.121/32
- MAC: 02:01:b5:6d:ad:ac
- State: UP

**Docker Bridges:**
- docker0: 172.17.0.1/16 (DOWN - minimal Docker usage)
- docker_gwbridge: 172.19.0.1/16 (UP)

### Listening Services

| Port | Service | Purpose | Access |
|------|---------|---------|--------|
| 22 | SSH | Remote access | Public (key-only) |
| 53 | dnsmasq | Local DNS server | Public |
| 80 | HAProxy | HTTP load balancer | Public |
| 443 | HAProxy | HTTPS load balancer | Public |
| 5432 | PostgreSQL | Database replica | **Server 1 ONLY** |
| 8404 | HAProxy | Statistics dashboard | Public |

### Firewall Configuration

**Status:** Active and enabled

**Active Rules:**
1. Port 22 - SSH (public, key-only authentication)
2. Port 80 - HAProxy HTTP (public)
3. Port 443 - HAProxy HTTPS (public)
4. Port 53 UDP/TCP - DNS (public)
5. Port 8404 - HAProxy Stats (public)
6. Port 5432 - PostgreSQL (217.154.252.167 ONLY - Server 1)
7. Port 3000 - Grafana health checks (74.208.234.121 - loopback)

**fail2ban Active:**
- SSH protection enabled
- Ban time: 24 hours
- Max retries: 3
- Currently banned: 94+ malicious IPs

---

## Security Configuration

### SSH Configuration

**SECURITY STATUS: HARDENED (Server 2 Standard)**

**SSH Service:** Active (running)
**Port:** 22
**Authentication:** **SSH key-only** (password authentication disabled)
**Root Login:** Key-based only (prohibit-password)

**Security Measures:**
- Password authentication: DISABLED
- Public key authentication: ENABLED
- Challenge-response authentication: DISABLED
- Root login: SSH key only

**Authorized Keys:**
- Primary user key: ssh-ed25519 (server3-staging)
- Colleague key: ssh-ed25519 (additional access)

**SSH Configuration File:** /etc/ssh/sshd_config

### fail2ban Configuration

**Status:** ACTIVE AND RUNNING

**Configuration:**
- Jail: sshd (enabled)
- Ban time: 86400 seconds (24 hours)
- Find time: 600 seconds (10 minutes)
- Max retry: 3 attempts
- Action: UFW block

**Statistics:**
- Currently failed: Variable
- Total banned: 94+ IPs
- Ban action: UFW firewall REJECT

**Configuration File:** /etc/fail2ban/jail.local

### Firewall Security

**UFW Status:** Active

**PostgreSQL Port Security:**
- Port 5432: Restricted to Server 1 (217.154.252.167) ONLY
- Public access: BLOCKED
- IPv6: Blocked

**Other Ports:**
- SSH (22): Public, but protected by key-only auth + fail2ban
- HTTP/HTTPS (80/443): Public (load balancer function)
- DNS (53): Public (DNS server function)
- HAProxy Stats (8404): Public (consider restricting)

### Automatic Security Updates

**Status:** ENABLED

**Configuration:**
- Package updates: Daily check
- Download upgradeable: Enabled
- Unattended upgrade: Enabled
- Auto-clean interval: 7 days

**Allowed Origins:**
- Ubuntu jammy-security
- Ubuntu ESM Apps security
- Ubuntu ESM Infra security

**Configuration Files:**
- /etc/apt/apt.conf.d/50unattended-upgrades
- /etc/apt/apt.conf.d/20auto-upgrades

---

## Production Database Services

**ROLE: PostgreSQL Streaming Replication Replica (Staging Server)**

### PostgreSQL 14 (Replication Replica)

**Service:** postgresql@14-main.service
**Status:** Active (online,recovery)
**Version:** PostgreSQL 14.19 (Ubuntu 14.19-0ubuntu0.22.04.1)
**Port:** 5432
**Purpose:** Hot standby replica of Server 1 database (staging environment)

**Data Directory:**
- Location: /var/lib/postgresql/14/main/
- Size: ~15.1 GB (replicated data from Server 1)
- Role: Streaming replication replica (standby)
- Replication method: Streaming replication
- Replication slot: server3_replica_slot

**Replication Configuration:**
- Master Server: 217.154.252.167 (Server 1)
- Replication User: replicator
- Replication Mode: Asynchronous streaming
- Status: STREAMING (real-time)
- Lag: <10 seconds (typical)

**Configuration Files:**
- postgresql.conf: /etc/postgresql/14/main/postgresql.conf
- pg_hba.conf: /etc/postgresql/14/main/pg_hba.conf
- postgresql.auto.conf: /var/lib/postgresql/14/main/postgresql.auto.conf

**Key Settings:**
- max_connections: 400 (matches Server 1)
- hot_standby: on (read-only queries enabled)
- listen_addresses: '*'
- primary_conninfo: Configured for Server 1
- primary_slot_name: server3_replica_slot

**Recovery Configuration:**
- standby.signal: Present (marks as replica)
- Recovery mode: Active
- Can be promoted to master if Server 1 fails

**Replicated Databases:**
1. fandom_tracking - Main production database
2. fandom_tracking_staging - Staging database
3. message_analysis - Analytics database
4. grafana_shared - Grafana dashboards (read-only)
5. postgres - System database
6. template0, template1 - Template databases

**Access Mode:**
- Read-only queries: ENABLED
- Write operations: BLOCKED (replica mode)
- Failover: Can be promoted to master

### pgpool-II Status

**Previous Status:** WAS running (connection pooler)
**Current Status:** REMOVED (cleaned up during staging conversion)
**Reason:** Not needed for streaming replication replica

---

## Load Balancer Services

### HAProxy

**Service:** haproxy.service
**Status:** Active (running since October 23, 2025)
**Version:** 2.4.24
**Uptime:** ~4 weeks

**Listening Ports:**
- 80: HTTP frontend (redirects to HTTPS)
- 443: HTTPS frontend (primary team access)
- 8404: Statistics dashboard + Prometheus metrics

**Configuration File:** /etc/haproxy/haproxy.cfg

**Frontend Configuration:**

```
http_frontend:
  - Port 80: HTTP (auto-redirect to HTTPS)
  - Port 443: HTTPS (SSL termination)
  - Health endpoint: /lb-health
  - Security headers: HSTS, X-Frame-Options, X-Content-Type-Options
  - Redirect: HTTP → HTTPS (301)

stats:
  - Port 8404: Statistics dashboard
  - Authentication: admin / HaproxyStats2025!
  - Prometheus metrics: /metrics endpoint
  - Refresh: 5 seconds
```

**Backend Configuration:**

```
grafana_cluster:
  - Load balancing: Round robin
  - Session persistence: Cookie-based (GRAFANA_SERVER)
  - Health checks: GET /api/health every 5 seconds

  Backends:
  - server1-grafana: 217.154.252.167:3000 (primary, HTTP)
    - Health check interval: 5s
    - Fall threshold: 3 failures (15s)
    - Rise threshold: 2 successes (10s)

  - server2-grafana: 74.208.113.3:3000 (backup, HTTPS)
    - Only activated if server1 fails
    - SSL: verify none (accepts self-signed cert)
```

**SSL/TLS Configuration:**
- Certificate: /etc/haproxy/certs/monitoring.pem
- Type: Self-signed, RSA 4096-bit
- Validity: 10 years
- CN: monitoring.local
- SAN: monitoring.local, grafana.local, monitoring.fandom.local, IP:74.208.234.121

**Metrics Export:**
- Prometheus exporter built-in
- Endpoint: http://74.208.234.121:8404/metrics
- Format: Prometheus text format
- Metrics: Backend health, request rates, response times, sessions

**Current Backend Status:**
- server1-grafana: UP (primary, handling traffic)
- server2-grafana: UP (backup, idle)

**Backup Configuration Files:**
- /etc/haproxy/haproxy.cfg (current)
- ~/server3-config-backup/haproxy.cfg.backup (pre-staging backup)

---

## DNS Services

### dnsmasq

**Service:** dnsmasq.service
**Status:** Active (running since October 22, 2025)
**Uptime:** ~4 weeks

**Listening:**
- 127.0.0.1:53 (localhost)
- 74.208.234.121:53 (external interface)

**Configuration File:** /etc/dnsmasq.d/monitoring.conf

**DNS Zones Configured:**

```
Local domain: fandom.local

DNS Entries:
  monitoring.fandom.local    → 74.208.234.121
  grafana.fandom.local       → 74.208.234.121
  monitoring.local           → 74.208.234.121
  grafana.local              → 74.208.234.121
  server1.fandom.local       → 217.154.252.167
  server2.fandom.local       → 74.208.113.3
  server3.fandom.local       → 74.208.234.121
```

**Upstream DNS:**
- Primary: 8.8.8.8 (Google DNS)
- Secondary: 8.8.4.4 (Google DNS)

**Cache:**
- Cache size: 1000 entries
- Query logging: Enabled
- Log file: /var/log/dnsmasq.log

**Purpose:**
- Resolve monitoring.local to load balancer
- Provide friendly names for all servers
- Forward non-local queries to Google DNS

**Backup Configuration:**
- ~/server3-config-backup/dnsmasq.conf.backup

---

## Data Storage and Disk Usage

### Current Disk Space Status

**Total: 233GB, Used: 197GB (85%), Available: 37GB**

**Status:** Healthy (cleaned up from 91% to 85%)

**Major Consumers:**

1. **/var: ~180GB**
   - /var/lib/postgresql: 15.1GB (replica data from basebackup)
   - /var/log: Managed (log rotation configured)
   - /var/lib/docker: ~2GB (minimal usage)

2. **/root: Cleaned**
   - /root/fandom_backups: REMOVED (was 23GB)
   - /root/Monitoring-System: 1.7MB (documentation)
   - Old PostgreSQL data: REMOVED (was 12GB)

3. **System:**
   - /swapfile: 8.1GB
   - /usr: 2.3GB

### Cleanup Performed (November 18-19, 2025)

**Space Freed: ~35GB**

**Actions Taken:**
1. Removed /root/fandom_backups/ (23GB freed)
2. Removed /var/lib/postgresql/14/main.backup.original (12GB freed)
3. Cleaned old journal logs (256MB freed)
4. Configured log rotation to prevent future accumulation

**Before:** 212GB / 233GB (91% full)
**After:** 197GB / 233GB (85% full)

---

## Configuration Files

### Critical Configuration Backups

**Backup Directory:** ~/server3-config-backup/
**Created:** November 18, 2025
**Purpose:** Pre-staging conversion backup

**Backed Up Files:**
- haproxy.cfg.backup (2.3K)
- dnsmasq.conf.backup (28K)
- postgresql.conf.backup (42K)
- pg_hba.conf.backup (5.1K)
- pgpool.conf.backup (42K) - historical reference
- sshd_config.backup (3.2K)
- ufw-rules-before.txt (1.4K)

### HAProxy Configuration

**Main Config:** /etc/haproxy/haproxy.cfg
**Backup:** ~/server3-config-backup/haproxy.cfg.backup

**SSL Certificates:**
- Directory: /etc/haproxy/certs/
- monitoring.crt - Public certificate
- monitoring.key - Private key
- monitoring.pem - Combined for HAProxy (haproxy:haproxy ownership)

### dnsmasq Configuration

**Main Config:** /etc/dnsmasq.d/monitoring.conf
**Backup:** ~/server3-config-backup/dnsmasq.conf.backup

### PostgreSQL Configuration

**Main Config:** /etc/postgresql/14/main/postgresql.conf
**Access Control:** /etc/postgresql/14/main/pg_hba.conf
**Auto Config:** /var/lib/postgresql/14/main/postgresql.auto.conf
**Backups:** ~/server3-config-backup/

**Symlinks in Data Directory:**
```
/var/lib/postgresql/14/main/postgresql.conf → /etc/postgresql/14/main/postgresql.conf
/var/lib/postgresql/14/main/pg_hba.conf → /etc/postgresql/14/main/pg_hba.conf
/var/lib/postgresql/14/main/pg_ident.conf → /etc/postgresql/14/main/pg_ident.conf
```

### SSH Configuration

**Main Config:** /etc/ssh/sshd_config
**Backup:** ~/server3-config-backup/sshd_config.backup

**Key Changes from Default:**
- PasswordAuthentication: no
- PermitRootLogin: prohibit-password
- PubkeyAuthentication: yes
- ChallengeResponseAuthentication: no

### fail2ban Configuration

**Main Config:** /etc/fail2ban/jail.local

**SSH Jail Configuration:**
```ini
[sshd]
enabled = true
port = 22
logpath = /var/log/auth.log
maxretry = 3
bantime = 86400
findtime = 600
```

### Security Updates Configuration

**Unattended Upgrades:** /etc/apt/apt.conf.d/50unattended-upgrades
**Auto Upgrades:** /etc/apt/apt.conf.d/20auto-upgrades

---

## Access and Credentials

### SSH Access

**Method:** SSH key authentication ONLY
**Port:** 22
**Root Access:** Key-based only

**SSH Alias Configuration:**
```
Host load_server
    HostName 74.208.234.121
    User root
    IdentityFile C:\Users\ASH\.ssh\server3_ed25519
    IdentitiesOnly yes
```

**Connection:**
```bash
ssh load_server
# No password required - uses SSH key
```

**Authorized Keys:**
- Location: /root/.ssh/authorized_keys
- Permissions: 600 (postgres:postgres)
- Keys: 2 ED25519 keys (user + colleague)

### Service Credentials

**HAProxy Statistics:**
- URL: http://74.208.234.121:8404
- Username: admin
- Password: HaproxyStats2025!
- Access: Password-protected web interface

**PostgreSQL Replication:**
- Port: 5432 (replica, read-only)
- Replication User: replicator
- Master Server: 217.154.252.167
- Access: From Server 1 only (firewall restricted)

**Password File:**
- Location: /var/lib/postgresql/.pgpass
- Format: hostname:port:database:username:password
- Permissions: 0600 (postgres:postgres)

---

## Automated Maintenance

### Log Rotation

**PostgreSQL Logs:**
- Configuration: /etc/logrotate.d/postgresql-14
- Rotation: Daily
- Retention: 7 days
- Max size: 100MB per file
- Compression: Enabled (delayed)

**System Logs:**
- Managed by logrotate
- Standard Ubuntu configuration

### Replication Health Monitoring

**Script:** /usr/local/bin/check_replication.sh
**Schedule:** Every 5 minutes (cron)
**Log:** /var/log/replication_check.log

**Checks Performed:**
- PostgreSQL service status
- Recovery mode verification
- Replication lag calculation
- Alert thresholds: 60s warning, 300s critical

**Cron Configuration:**
```bash
*/5 * * * * /usr/local/bin/check_replication.sh >> /var/log/replication_check.log 2>&1
```

### Automatic Security Updates

**Status:** ENABLED

**Update Schedule:**
- Package list update: Daily
- Security updates: Automatic
- Kernel updates: Automatic (no auto-reboot)

**Configuration:**
- Allowed origins: Security updates only
- Auto-reboot: Disabled (manual control)
- Cleanup: Weekly

---

## Backup and Recovery

### Configuration Backups

**Location:** ~/server3-config-backup/
**Contents:** All critical service configurations
**Created:** November 18, 2025 (pre-staging conversion)

**Backup Script Location:** None (manual backup performed)

### PostgreSQL Data Backup

**Method:** Streaming replication from Server 1
**Data Snapshot:** November 18, 2025 (pg_basebackup)
**Size:** 15.1 GB
**Real-time Updates:** Continuous WAL streaming

**Backup Process:**
- Base backup: pg_basebackup from Server 1
- Continuous: WAL streaming (replication)
- Point-in-time recovery: Possible from WAL archives

### Recovery Procedures

**If Load Balancer Fails:**
```bash
systemctl restart haproxy
systemctl status haproxy
journalctl -u haproxy -n 50
```

**If DNS Fails:**
```bash
systemctl restart dnsmasq
systemctl status dnsmasq
journalctl -u dnsmasq -n 50
```

**If PostgreSQL Replica Fails:**
```bash
systemctl restart postgresql
pg_lsclusters
sudo -u postgres psql -c "SELECT status, slot_name, latest_end_lsn, latest_end_time FROM pg_stat_wal_receiver;"
```

**If Replication Breaks:**
1. Check network connectivity to Server 1
2. Verify replication slot exists on Server 1
3. Check pg_stat_wal_receiver for errors
4. Review PostgreSQL logs: /var/lib/postgresql/14/main/log/
5. If necessary, re-sync from Server 1 (pg_basebackup)

**Configuration Restoration:**
```bash
# Restore from backup
cp ~/server3-config-backup/haproxy.cfg.backup /etc/haproxy/haproxy.cfg
cp ~/server3-config-backup/dnsmasq.conf.backup /etc/dnsmasq.d/monitoring.conf
cp ~/server3-config-backup/postgresql.conf.backup /etc/postgresql/14/main/postgresql.conf

# Restart services
systemctl restart haproxy
systemctl restart dnsmasq
systemctl restart postgresql
```

---

## Server Role Summary

**Server 3 serves as:**

1. **Staging Server** (Primary Role)
   - PostgreSQL replica with production data
   - Read-only database access
   - Can be promoted to master if needed
   - Isolated from production writes

2. **Load Balancer** (Secondary Role)
   - Routes team traffic to healthy Grafana
   - HTTPS termination
   - Health checking
   - Session persistence

3. **DNS Server** (Tertiary Role)
   - Local DNS for monitoring.local
   - Team DNS resolution
   - Caching DNS proxy

**Complexity:** Medium-High (multiple roles, but simplified from previous)

**Risk:** Medium (security hardened, good disk space, staging isolation)

**Recovery Priority:** HIGH (critical for team access and staging)

---

## Architecture Position

**Server 3 in Infrastructure:**

```
TEAM ACCESS
     ↓
[Server 3 - Load Balancer + DNS]
     ↓ Routes to healthy backend
     ├──→ Server 1 Grafana (Primary)
     └──→ Server 2 Grafana (Backup)

DATABASE REPLICATION (STAGING)
Server 1 PostgreSQL (Master)
     ↓ Streaming WAL (Asynchronous)
[Server 3 - PostgreSQL Replica]
     ↓ Read-only staging environment
     ↓ Can be promoted if master fails
```

**Critical for:**
- Team monitoring access (load balancer)
- DNS resolution (monitoring.local)
- Staging database environment
- Database disaster recovery (replica)

**If Server 3 fails:**
- Load balancer down (team must use direct IPs)
- DNS down (team must use IPs, not monitoring.local)
- Staging database unavailable
- Lose database failover capability

---

## Comparison: Server 3 vs Others

| Aspect | Server 3 | Server 1 | Server 2 |
|--------|----------|----------|----------|
| **CPU** | 4 cores | 12 cores | 4 cores |
| **RAM** | 7.7 GB | 24 GB | 7.7 GB |
| **Disk** | 233 GB (85% used) | 698 GB (24%) | 233 GB (25%) |
| **Primary Role** | Staging + Load Balancer | Production Database + Monitoring | Backup Monitoring |
| **PostgreSQL** | Replica (staging) | Master (production) | Monitors only |
| **pgpool2** | Removed | Yes | No |
| **Docker** | Minimal | Heavy | Heavy |
| **Security** | Hardened | Not hardened | Fully hardened |
| **fail2ban** | Yes | No | Yes |
| **SSH Keys** | Yes (ED25519) | Unknown | Yes |
| **Disk Risk** | Low | Low | Low |
| **Recovery Priority** | HIGH | CRITICAL | HIGH |

---

## Quick Reference

### Access Server

**SSH Connection:**
```bash
ssh load_server
# Or directly:
ssh root@74.208.234.121
```

### Check Services

```bash
# All services
systemctl status haproxy
systemctl status dnsmasq
systemctl status postgresql
systemctl status fail2ban

# PostgreSQL cluster status
pg_lsclusters

# Replication status
sudo -u postgres psql -c "SELECT pg_is_in_recovery();"
sudo -u postgres psql -c "SELECT status, slot_name, latest_end_lsn, latest_end_time, EXTRACT(EPOCH FROM (now() - latest_end_time))::INT AS lag_seconds FROM pg_stat_wal_receiver;"
```

### Check Disk Space

```bash
df -h
du -sh /var/lib/postgresql/14/main/
```

### HAProxy Stats

- URL: http://74.208.234.121:8404
- Credentials: admin / HaproxyStats2025!

### Test DNS

```bash
nslookup monitoring.local 127.0.0.1
```

### View Logs

```bash
tail -f /var/log/haproxy.log
tail -f /var/log/dnsmasq.log
tail -f /var/lib/postgresql/14/main/log/postgresql-$(date +%Y-%m-%d).log
tail -f /var/log/replication_check.log
```

### Security Status

```bash
# fail2ban status
fail2ban-client status
fail2ban-client status sshd

# Firewall status
ufw status numbered

# SSH configuration
grep -E "^(PasswordAuthentication|PermitRootLogin|PubkeyAuthentication)" /etc/ssh/sshd_config
```

---

## Verification Checklist

- [x] Can SSH to server: `ssh load_server`
- [x] SSH key-only authentication working
- [x] Password authentication disabled
- [x] fail2ban running and active
- [x] HAProxy running: `systemctl status haproxy`
- [x] dnsmasq running: `systemctl status dnsmasq`
- [x] Both backends UP: http://74.208.234.121:8404
- [x] DNS resolving: `nslookup monitoring.local 127.0.0.1`
- [x] HTTPS working: `curl -k -I https://localhost`
- [x] PostgreSQL replica streaming: `pg_lsclusters`
- [x] Replication lag <60 seconds
- [x] Disk space <90%: `df -h`
- [x] Firewall active: `ufw status`
- [x] PostgreSQL port restricted to Server 1 only
- [x] Automatic security updates enabled
- [x] Log rotation configured
- [x] Replication health monitoring active

---

## Change Log

| Date | Change | Performed By | Impact |
|------|--------|--------------|--------|
| 2025-10-21 | HAProxy installed | Infrastructure team | Load balancer deployed |
| 2025-10-22 | dnsmasq configured | Infrastructure team | Local DNS active |
| 2025-10-22 | SSL certificates created | Infrastructure team | HTTPS enabled |
| 2025-10-23 | Both backends healthy | Infrastructure team | Failover functional |
| 2025-11-18 | Server cleanup initiated | Infrastructure team | Disk space freed (35GB) |
| 2025-11-18 | Security hardening applied | Infrastructure team | Server 2 standard implemented |
| 2025-11-18 | SSH key authentication configured | Infrastructure team | Password auth disabled |
| 2025-11-18 | fail2ban installed and configured | Infrastructure team | 94+ IPs banned |
| 2025-11-18 | Firewall rules hardened | Infrastructure team | PostgreSQL restricted to Server 1 |
| 2025-11-18 | Old PostgreSQL data removed | Infrastructure team | 12GB freed |
| 2025-11-18 | Old backups removed | Infrastructure team | 23GB freed |
| 2025-11-18 | PostgreSQL 14 installed | Infrastructure team | Fresh installation |
| 2025-11-18 | pg_basebackup completed | Infrastructure team | 15.1GB replicated from Server 1 |
| 2025-11-19 | PostgreSQL replica started | Infrastructure team | Streaming replication active |
| 2025-11-19 | max_connections increased to 400 | Infrastructure team | Match Server 1 settings |
| 2025-11-19 | Replication verified | Infrastructure team | 1-second lag, streaming status |
| 2025-11-19 | Log rotation configured | Infrastructure team | Prevent log overflow |
| 2025-11-19 | Health monitoring script deployed | Infrastructure team | 5-minute replication checks |
| 2025-11-19 | Automatic security updates enabled | Infrastructure team | Daily security patches |
| 2025-11-19 | Documentation updated | Infrastructure team | Complete staging environment |

---

## Summary

Server 3 has been successfully converted from a production database replica with critical disk space and security issues into a secure, well-maintained staging environment. The server now runs:

- **Staging Database:** Real-time replica of production database (read-only, 1-second lag)
- **Load Balancer:** HAProxy routing team to healthy Grafana instances
- **DNS Server:** dnsmasq providing local DNS resolution
- **Security:** Hardened to Server 2 standard (SSH keys, fail2ban, restricted firewall)
- **Monitoring:** Automated health checks and replication lag monitoring
- **Maintenance:** Log rotation, automatic security updates, disk space management

The server is production-ready and follows best practices for security, reliability, and maintainability.

---
