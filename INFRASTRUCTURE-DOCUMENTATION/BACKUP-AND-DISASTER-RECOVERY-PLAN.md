# Backup and Disaster Recovery Plan

## Document Information

| Field | Value |
|-------|-------|
| Document Title | Backup and Disaster Recovery Plan |
| Version | 1.0 |
| Last Updated | November 2025 |
| Classification | Internal - Infrastructure |
| Owner | Infrastructure Team |

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Infrastructure Overview](#2-infrastructure-overview)
3. [Backup Strategy](#3-backup-strategy)
4. [Replication Strategy](#4-replication-strategy)
5. [High Availability Configuration](#5-high-availability-configuration)
6. [Recovery Objectives](#6-recovery-objectives)
7. [Disaster Recovery Procedures](#7-disaster-recovery-procedures)
8. [Failover Procedures](#8-failover-procedures)
9. [Testing and Validation](#9-testing-and-validation)
10. [Maintenance Schedule](#10-maintenance-schedule)
11. [Contact and Escalation](#11-contact-and-escalation)

---

## 1. Executive Summary

This document outlines the comprehensive backup and disaster recovery strategy for the Fandom production infrastructure. The strategy ensures business continuity through:

- Automated daily backups with point-in-time recovery capability
- Real-time streaming replication to a standby server
- Load-balanced monitoring services with automatic failover
- Documented recovery procedures with defined RTO/RPO targets

### Key Components

| Component | Primary Location | Backup/Replica Location |
|-----------|-----------------|------------------------|
| PostgreSQL Database | Server 1 (Production) | Server 3 (Streaming Replica) |
| Database Backups | Server 3 (pgBackRest) | Local encrypted storage |
| Grafana Monitoring | Server 1 (Primary) | Server 2 (Backup) |
| Prometheus Metrics | Server 1 | 30-day retention |

---

## 2. Infrastructure Overview

### 2.1 Server Inventory

#### Server 1 - Production Server
- **IP Address**: 217.154.252.167
- **Role**: Primary production server
- **Services**:
  - PostgreSQL 14 (Primary)
  - pgpool2 (Connection pooling on port 6432)
  - Grafana (Monitoring dashboard)
  - Prometheus (Metrics collection)
  - Docker containers (Application services)

#### Server 2 - Backup Server
- **IP Address**: 74.208.113.3
- **Role**: Backup and secondary services
- **Services**:
  - Grafana (Backup instance)
  - Application backup services

#### Server 3 - Staging/Replica Server
- **IP Address**: 74.208.234.121
- **Role**: Database replica and load balancer
- **Services**:
  - PostgreSQL 14 (Streaming Replica)
  - HAProxy (Load balancer)
  - pgBackRest (Backup repository)
  - cAdvisor (Container metrics)
  - node_exporter (System metrics)

### 2.2 Network Topology

```
                                    INTERNET
                                        |
                                        v
                        +---------------+---------------+
                        |     Server 3 (HAProxy)        |
                        |     74.208.234.121            |
                        |     Ports: 80, 443            |
                        +---------------+---------------+
                                        |
                    +-------------------+-------------------+
                    |                                       |
                    v                                       v
    +---------------+---------------+       +---------------+---------------+
    |     Server 1 (Primary)        |       |     Server 2 (Backup)         |
    |     217.154.252.167           |       |     74.208.113.3              |
    |     Grafana: 3000             |       |     Grafana: 3000             |
    |     PostgreSQL: 5432          |       |                               |
    |     pgpool2: 6432             |       |                               |
    +---------------+---------------+       +-------------------------------+
                    |
                    | Streaming Replication
                    v
    +---------------+---------------+
    |     Server 3 (Replica)        |
    |     PostgreSQL: 5432          |
    |     pgBackRest Repository     |
    +-------------------------------+
```

---

## 3. Backup Strategy

### 3.1 Backup Tool: pgBackRest

pgBackRest is configured for enterprise-grade PostgreSQL backups with the following features:

- **Encryption**: AES-256-CBC encryption for all backups
- **Compression**: LZ4 compression for optimal storage efficiency
- **Parallel Processing**: 4 concurrent processes for faster backups
- **Archive Management**: Asynchronous WAL archiving with 1GB queue

### 3.2 Backup Configuration

**Location**: `/etc/pgbackrest/pgbackrest.conf` on Server 3

```ini
[global]
repo1-path=/var/lib/pgbackrest
repo1-retention-full=2
repo1-retention-diff=7
process-max=4
compress-type=lz4
compress-level=3
repo1-cipher-type=aes-256-cbc
archive-async=y
archive-get-queue-max=1GB

[production]
pg1-host=217.154.252.167
pg1-host-user=postgres
pg1-path=/var/lib/postgresql/14/main
pg1-port=5432
pg2-path=/var/lib/postgresql/14/main
pg2-port=5432
backup-standby=y
```

### 3.3 Backup Schedule

| Backup Type | Frequency | Retention | Typical Size |
|-------------|-----------|-----------|--------------|
| Full Backup | Weekly (Sunday 03:00 UTC) | 2 versions | 13-26 GB |
| Differential Backup | Daily (02:00 UTC) | 7 versions | 100 MB - 10 GB |
| WAL Archive | Continuous | Until oldest backup expires | Variable |

### 3.4 Backup Storage Requirements

| Component | Current Size | Maximum Size | Location |
|-----------|--------------|--------------|----------|
| Full Backups | ~27 GB | 52 GB (2 versions) | /var/lib/pgbackrest/backup |
| Differential Backups | ~20 GB | 70 GB (7 versions) | /var/lib/pgbackrest/backup |
| WAL Archives | ~50 GB | 100 GB | /var/lib/pgbackrest/archive |
| **Total** | ~97 GB | **222 GB** | Server 3 |

### 3.5 Backup Verification Commands

```bash
# Check backup status
pgbackrest info --stanza=production

# Verify backup integrity
pgbackrest verify --stanza=production

# List all backups with details
pgbackrest info --stanza=production --output=json
```

---

## 4. Replication Strategy

### 4.1 Streaming Replication Configuration

PostgreSQL streaming replication provides real-time data synchronization between Server 1 (Primary) and Server 3 (Replica).

#### Primary Server Configuration (Server 1)

**File**: `/etc/postgresql/14/main/postgresql.conf`

```ini
wal_level = replica
max_wal_senders = 10
wal_keep_size = 2GB
max_replication_slots = 10
synchronous_commit = on
```

**File**: `/etc/postgresql/14/main/pg_hba.conf`

```
host    replication     replicator      74.208.234.121/32       scram-sha-256
```

#### Replica Server Configuration (Server 3)

**File**: `/etc/postgresql/14/main/postgresql.conf`

```ini
hot_standby = on
primary_conninfo = 'host=217.154.252.167 port=5432 user=replicator'
primary_slot_name = 'server3_replica_slot'
```

### 4.2 Replication Monitoring

```bash
# Check replication status on Primary (Server 1)
sudo -u postgres psql -c "SELECT client_addr, state, sent_lsn, write_lsn, replay_lsn, sync_state FROM pg_stat_replication;"

# Check replication lag
sudo -u postgres psql -c "SELECT now() - pg_last_xact_replay_timestamp() AS replication_lag;"

# Check replication slot status
sudo -u postgres psql -c "SELECT slot_name, active, restart_lsn FROM pg_replication_slots;"
```

### 4.3 Replication Lag Thresholds

| Lag Duration | Severity | Action Required |
|--------------|----------|-----------------|
| < 1 second | Normal | No action |
| 1-30 seconds | Warning | Monitor closely |
| 30-60 seconds | Critical | Investigate network/load |
| > 60 seconds | Emergency | Immediate intervention |

---

## 5. High Availability Configuration

### 5.1 HAProxy Load Balancer

HAProxy on Server 3 provides high availability for Grafana monitoring services.

**Configuration**: `/etc/haproxy/haproxy.cfg`

```
backend grafana_cluster
    mode http
    balance roundrobin
    option httpchk GET /api/health
    http-check expect status 200
    cookie GRAFANA_SERVER insert indirect nocache
    server server1-grafana 217.154.252.167:3000 check inter 5s fall 3 rise 2 cookie server1
    server server2-grafana 74.208.113.3:3000 check inter 5s fall 3 rise 2 backup cookie server2
```

### 5.2 Failover Behavior

| Scenario | Primary (Server 1) | Backup (Server 2) | User Impact |
|----------|-------------------|-------------------|-------------|
| Normal Operation | Active | Standby | None |
| Server 1 Grafana Down | Failed | Active | < 15 seconds |
| Server 1 Recovery | Active | Standby | None |
| Both Servers Down | Failed | Failed | Service unavailable |

### 5.3 Health Check Endpoints

| Service | Endpoint | Expected Response |
|---------|----------|-------------------|
| Grafana | /api/health | HTTP 200 |
| HAProxy Stats | :8404/stats | HTTP 200 |
| Prometheus | :9090/-/healthy | HTTP 200 |
| PostgreSQL | Port 5432 | Connection accepted |

---

## 6. Recovery Objectives

### 6.1 Recovery Point Objective (RPO)

| Scenario | RPO | Method |
|----------|-----|--------|
| Database corruption | < 5 minutes | WAL replay from archive |
| Server failure | < 1 minute | Streaming replication |
| Data center failure | < 24 hours | Full backup restore |
| Accidental deletion | Point-in-time | pgBackRest PITR |

### 6.2 Recovery Time Objective (RTO)

| Scenario | RTO | Procedure |
|----------|-----|-----------|
| Grafana failover | < 15 seconds | Automatic (HAProxy) |
| PostgreSQL replica promotion | < 5 minutes | Manual promotion |
| Full database restore | < 2 hours | pgBackRest restore |
| Complete infrastructure rebuild | < 8 hours | Full disaster recovery |

---

## 7. Disaster Recovery Procedures

### 7.1 Scenario: Primary Database Server Failure (Server 1)

#### Severity: CRITICAL

#### Steps:

1. **Assess the situation**
   ```bash
   # From Server 3, check if primary is reachable
   ping -c 3 217.154.252.167

   # Check replication status
   sudo -u postgres psql -c "SELECT pg_is_in_recovery();"
   ```

2. **Promote replica to primary (Server 3)**
   ```bash
   # Stop replication and promote
   sudo -u postgres pg_ctlcluster 14 main promote

   # Verify promotion
   sudo -u postgres psql -c "SELECT pg_is_in_recovery();"
   # Should return 'f' (false)
   ```

3. **Update application connection strings**
   - Change database host from 217.154.252.167 to 74.208.234.121
   - Update pgpool2 configuration if applicable

4. **Update HAProxy configuration**
   ```bash
   # Edit /etc/haproxy/haproxy.cfg
   # Add PostgreSQL backend pointing to new primary
   sudo systemctl reload haproxy
   ```

5. **Notify stakeholders**
   - Send incident notification
   - Update status page

### 7.2 Scenario: Database Corruption

#### Severity: HIGH

#### Steps:

1. **Stop affected services**
   ```bash
   sudo systemctl stop postgresql
   ```

2. **Identify corruption extent**
   ```bash
   # Check PostgreSQL logs
   sudo tail -100 /var/log/postgresql/postgresql-14-main.log
   ```

3. **Restore from backup**
   ```bash
   # List available backups
   pgbackrest info --stanza=production

   # Restore to specific point in time
   pgbackrest restore --stanza=production \
     --target="2025-11-20 10:00:00" \
     --target-action=promote \
     --type=time \
     --delta
   ```

4. **Start PostgreSQL**
   ```bash
   sudo systemctl start postgresql
   ```

5. **Verify data integrity**
   ```bash
   sudo -u postgres psql -c "SELECT count(*) FROM critical_table;"
   ```

### 7.3 Scenario: Accidental Data Deletion

#### Severity: HIGH

#### Steps:

1. **Identify deletion time**
   ```bash
   # Check PostgreSQL logs for DELETE statements
   sudo grep -i "delete" /var/log/postgresql/postgresql-14-main.log
   ```

2. **Perform point-in-time recovery**
   ```bash
   # Restore to just before deletion
   pgbackrest restore --stanza=production \
     --target="2025-11-20 09:59:00" \
     --target-action=promote \
     --type=time \
     --db-include=fandom_tracking
   ```

3. **Extract needed data**
   ```bash
   # Dump recovered data
   pg_dump -h localhost -U postgres -t affected_table > recovered_data.sql
   ```

4. **Restore to current production**
   ```bash
   # Import recovered data
   psql -h 217.154.252.167 -U postgres -d fandom_tracking < recovered_data.sql
   ```

### 7.4 Scenario: Complete Site Failure

#### Severity: CRITICAL

#### Steps:

1. **Provision new infrastructure**
   - Deploy new server with matching specifications
   - Install required packages (PostgreSQL 14, Docker, etc.)

2. **Restore from offsite backup**
   ```bash
   # Install pgBackRest
   sudo apt install pgbackrest

   # Configure repository access
   # Copy /etc/pgbackrest/pgbackrest.conf from backup

   # Restore full backup
   pgbackrest restore --stanza=production --delta
   ```

3. **Restore Docker services**
   ```bash
   # Clone repository
   git clone <repository-url> ~/Monitoring-System

   # Start services
   docker-compose up -d
   ```

4. **Verify all services**
   ```bash
   # Check PostgreSQL
   sudo systemctl status postgresql

   # Check Docker containers
   docker ps

   # Check Prometheus targets
   curl http://localhost:9090/api/v1/targets
   ```

5. **Update DNS/Load balancer**
   - Point traffic to new infrastructure
   - Update monitoring endpoints

---

## 8. Failover Procedures

### 8.1 Automatic Failover (Grafana)

HAProxy automatically fails over Grafana traffic when:
- Health check fails 3 consecutive times (fall 3)
- Check interval: 5 seconds
- Maximum failover time: 15 seconds

No manual intervention required.

### 8.2 Manual Failover (PostgreSQL)

PostgreSQL failover requires manual intervention to prevent split-brain scenarios.

#### Pre-Failover Checklist

- [ ] Confirm primary is truly unavailable
- [ ] Check replication lag on replica
- [ ] Notify stakeholders
- [ ] Document incident start time

#### Failover Execution

```bash
# On Replica (Server 3)
sudo -u postgres pg_ctlcluster 14 main promote

# Verify promotion successful
sudo -u postgres psql -c "SELECT pg_is_in_recovery();"
```

#### Post-Failover Tasks

- [ ] Update connection strings
- [ ] Configure new replica (when original primary recovers)
- [ ] Update monitoring alerts
- [ ] Document incident resolution

---

## 9. Testing and Validation

### 9.1 Backup Testing Schedule

| Test Type | Frequency | Responsible |
|-----------|-----------|-------------|
| Backup verification | Weekly | Automated |
| Test restore | Monthly | Infrastructure Team |
| Full DR drill | Quarterly | Infrastructure Team |
| Documentation review | Semi-annually | Infrastructure Team |

### 9.2 Backup Verification Procedure

```bash
# Weekly automated verification
pgbackrest verify --stanza=production

# Monthly test restore (to separate location)
pgbackrest restore --stanza=production \
  --target-path=/tmp/restore-test \
  --recovery-option="recovery_target_action=promote"

# Verify restored data
psql -h /tmp/restore-test -U postgres -c "SELECT count(*) FROM critical_table;"

# Cleanup
rm -rf /tmp/restore-test
```

### 9.3 Replication Testing

```bash
# Verify replication is current
sudo -u postgres psql -c "
SELECT
  client_addr,
  state,
  pg_wal_lsn_diff(sent_lsn, replay_lsn) AS lag_bytes,
  sync_state
FROM pg_stat_replication;"

# Test replica read capability
psql -h 74.208.234.121 -U postgres -c "SELECT count(*) FROM pg_stat_activity;"
```
---

## Appendix A: Quick Reference Commands

### Backup Commands

```bash
# Check backup status
pgbackrest info --stanza=production

# Manual full backup
pgbackrest backup --stanza=production --type=full

# Manual differential backup
pgbackrest backup --stanza=production --type=diff

# Expire old backups
pgbackrest expire --stanza=production
```

### Replication Commands

```bash
# Check replication status
sudo -u postgres psql -c "SELECT * FROM pg_stat_replication;"

# Check replication lag
sudo -u postgres psql -c "SELECT now() - pg_last_xact_replay_timestamp();"

# Promote replica
sudo -u postgres pg_ctlcluster 14 main promote
```

### Service Commands

```bash
# PostgreSQL
sudo systemctl status postgresql
sudo systemctl restart postgresql

# HAProxy
sudo systemctl status haproxy
sudo systemctl reload haproxy

# Docker services
docker-compose ps
docker-compose restart
```