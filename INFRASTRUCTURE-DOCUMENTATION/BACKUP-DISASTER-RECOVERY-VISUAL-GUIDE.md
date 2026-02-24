# Backup and Disaster Recovery - Visual Guide

## Document Information

| Field | Value |
|-------|-------|
| Document Title | Backup and Disaster Recovery Visual Guide |
| Version | 1.0 |
| Last Updated | November 2025 |
| Related Document | BACKUP-AND-DISASTER-RECOVERY-PLAN.md |

---

## 1. Infrastructure Architecture Diagram

```
+==============================================================================+
|                           PRODUCTION INFRASTRUCTURE                           |
+==============================================================================+

                              +------------------+
                              |    INTERNET      |
                              +--------+---------+
                                       |
                                       | HTTPS (443)
                                       v
+------------------------------------------------------------------------------+
|                         SERVER 3 - LOAD BALANCER                             |
|                           74.208.234.121                                      |
|  +------------------------------------------------------------------------+  |
|  |                           HAProxy                                       |  |
|  |  - Ports: 80, 443 (HTTP/HTTPS)                                         |  |
|  |  - Port: 8404 (Stats Dashboard)                                        |  |
|  |  - Health checks every 5 seconds                                       |  |
|  |  - Automatic failover (fall 3, rise 2)                                 |  |
|  +------------------------------------------------------------------------+  |
+------------------------------------------------------------------------------+
                                       |
                    +------------------+------------------+
                    |                                     |
                    v PRIMARY                             v BACKUP
+--------------------------------+       +--------------------------------+
|    SERVER 1 - PRODUCTION       |       |    SERVER 2 - BACKUP           |
|      217.154.252.167           |       |      74.208.113.3              |
+--------------------------------+       +--------------------------------+
|                                |       |                                |
|  +----------+  +------------+  |       |  +------------+               |
|  |PostgreSQL|  |  Grafana   |  |       |  |  Grafana   |               |
|  |  Primary |  |  (Active)  |  |       |  |  (Standby) |               |
|  |  :5432   |  |   :3000    |  |       |  |   :3000    |               |
|  +----------+  +------------+  |       |  +------------+               |
|       |                        |       |                                |
|  +----------+  +------------+  |       +--------------------------------+
|  | pgpool2  |  | Prometheus |  |
|  |  :6432   |  |   :9090    |  |
|  +----------+  +------------+  |
|                                |
|  +----------+  +------------+  |
|  |  Docker  |  |   cAdvisor |  |
|  |Containers|  |   :8080    |  |
|  +----------+  +------------+  |
+--------------------------------+
         |
         | Streaming Replication (async)
         | WAL Archiving
         v
+------------------------------------------------------------------------------+
|                         SERVER 3 - REPLICA & BACKUP                          |
|                           74.208.234.121                                      |
|  +------------------------------------------------------------------------+  |
|  |  +----------------+    +------------------+    +------------------+     |  |
|  |  |   PostgreSQL   |    |    pgBackRest    |    |   node_exporter  |     |  |
|  |  |    Replica     |    | Backup Repository|    |      :9100       |     |  |
|  |  |     :5432      |    |                  |    +------------------+     |  |
|  |  +----------------+    +------------------+                             |  |
|  |                        | - Full Backups   |    +------------------+     |  |
|  |                        | - Diff Backups   |    |     cAdvisor     |     |  |
|  |                        | - WAL Archives   |    |      :8080       |     |  |
|  |                        | - Encrypted      |    +------------------+     |  |
|  |                        +------------------+                             |  |
|  +------------------------------------------------------------------------+  |
+------------------------------------------------------------------------------+
```

---

## 2. Data Flow Diagram

```
+==============================================================================+
|                              DATA FLOW DIAGRAM                                |
+==============================================================================+

     APPLICATION REQUESTS                    MONITORING DATA
            |                                      |
            v                                      v
    +---------------+                      +---------------+
    |   HAProxy     |                      |  Prometheus   |
    |  (Server 3)   |                      |  (Server 1)   |
    +-------+-------+                      +-------+-------+
            |                                      |
            |  Load Balance                        |  Scrape Metrics
            |                                      |
    +-------+-------+                      +-------+-------+
    |               |                      |               |
    v               v                      v               v
+-------+       +-------+            +----------+   +----------+
|Server1|       |Server2|            | Server 1 |   | Server 3 |
|Grafana|       |Grafana|            |  :9100   |   |  :9100   |
+-------+       +-------+            | :8080    |   | :8080    |
                                     +----------+   +----------+


     DATABASE WRITES                       DATABASE READS
            |                                      |
            v                                      v
    +---------------+                      +---------------+
    |   pgpool2     |                      |   pgpool2     |
    |    :6432      |                      |    :6432      |
    +-------+-------+                      +-------+-------+
            |                                      |
            v                                      |
    +---------------+                              |
    |  PostgreSQL   |<-----------------------------+
    |   Primary     |
    |   (Server 1)  |
    +-------+-------+
            |
            | Streaming Replication
            | (Real-time, Async)
            v
    +---------------+
    |  PostgreSQL   |
    |   Replica     |
    |   (Server 3)  |
    +---------------+
```

---

## 3. Backup Flow Diagram

```
+==============================================================================+
|                              BACKUP FLOW DIAGRAM                              |
+==============================================================================+

+-------------------+     +-------------------+     +-------------------+
|    FULL BACKUP    |     |   DIFF BACKUP     |     |   WAL ARCHIVING   |
|    (Weekly)       |     |    (Daily)        |     |   (Continuous)    |
+-------------------+     +-------------------+     +-------------------+
         |                         |                         |
         v                         v                         v
+------------------------------------------------------------------------+
|                        SERVER 1 - PRIMARY                               |
|                                                                         |
|    +-------------------+                                                |
|    |    PostgreSQL     |                                                |
|    |      Primary      |------------------------------------------+     |
|    |                   |                                          |     |
|    +-------------------+                                          |     |
|                                                                   |     |
+-------------------------------------------------------------------|-----+
                                                                    |
                    SSH + Encrypted Transfer                        |
                                                                    |
+-------------------------------------------------------------------|-----+
|                        SERVER 3 - BACKUP REPOSITORY               v     |
|                                                                         |
|    +-------------------+     +-------------------+     +------------+   |
|    |   pgBackRest      |     |   Full Backups    |     | WAL Archive|   |
|    |   Controller      |---->|   (~27 GB)        |     | (~50 GB)   |   |
|    |                   |     |   2 versions      |     |            |   |
|    +-------------------+     +-------------------+     +------------+   |
|                              |   Diff Backups    |                      |
|                              |   (~20 GB)        |                      |
|                              |   7 versions      |                      |
|                              +-------------------+                      |
|                                                                         |
|    Storage: /var/lib/pgbackrest                                         |
|    Encryption: AES-256-CBC                                              |
|    Compression: LZ4                                                     |
+-------------------------------------------------------------------------+


BACKUP SCHEDULE TIMELINE
========================

Sun     Mon     Tue     Wed     Thu     Fri     Sat     Sun
 |       |       |       |       |       |       |       |
 v       v       v       v       v       v       v       v
+---+   +---+   +---+   +---+   +---+   +---+   +---+   +---+
| F |   | D |   | D |   | D |   | D |   | D |   | D |   | F |
| U |   | I |   | I |   | I |   | I |   | I |   | I |   | U |
| L |   | F |   | F |   | F |   | F |   | F |   | F |   | L |
| L |   | F |   | F |   | F |   | F |   | F |   | F |   | L |
+---+   +---+   +---+   +---+   +---+   +---+   +---+   +---+
03:00   02:00   02:00   02:00   02:00   02:00   02:00   03:00
 UTC     UTC     UTC     UTC     UTC     UTC     UTC     UTC

         |<------------ WAL Archiving (Continuous) ------------>|
```

---

## 4. Replication Diagram

```
+==============================================================================+
|                           REPLICATION DIAGRAM                                 |
+==============================================================================+

+----------------------------------+
|     SERVER 1 - PRIMARY           |
|     217.154.252.167              |
+----------------------------------+
|                                  |
|  +----------------------------+  |
|  |      PostgreSQL 14         |  |
|  |        PRIMARY             |  |
|  +----------------------------+  |
|  |                            |  |
|  |  +---------+  +---------+  |  |
|  |  |  Data   |  |   WAL   |  |  |
|  |  |  Files  |  |  Files  |  |  |
|  |  +---------+  +----+----+  |  |
|  |                    |       |  |
|  +----------------------------+  |
|                       |          |
+-----------------------|----------+
                        |
                        | 1. WAL Streaming
                        |    (Real-time)
                        |
                        | 2. Replication Slot
                        |    (server3_replica_slot)
                        |
                        | 3. Async Replication
                        |    (< 1 second lag)
                        |
+-----------------------|----------+
|                       v          |
|  +----------------------------+  |
|  |      PostgreSQL 14         |  |
|  |        REPLICA             |  |
|  +----------------------------+  |
|  |                            |  |
|  |  +---------+  +---------+  |  |
|  |  |  Data   |  |   WAL   |  |  |
|  |  |  Files  |  |  Files  |  |  |
|  |  +---------+  +---------+  |  |
|  |                            |  |
|  |  Mode: Hot Standby         |  |
|  |  Read-Only Queries: Yes    |  |
|  +----------------------------+  |
|                                  |
+----------------------------------+
|     SERVER 3 - REPLICA           |
|     74.208.234.121               |
+----------------------------------+


REPLICATION STATES
==================

+-------------+     +-------------+     +-------------+
|   PRIMARY   |     |   REPLICA   |     |   STATUS    |
|   WRITES    |---->|   APPLIES   |---->|   CHECK     |
+-------------+     +-------------+     +-------------+
      |                   |                   |
      v                   v                   v
  +-------+           +-------+          +--------+
  | sent_ |    ==>    |replay_|   ==>    | LAG =  |
  | lsn   |           | lsn   |          | 0 bytes|
  +-------+           +-------+          +--------+
```

---

## 5. Failover Decision Tree

```
+==============================================================================+
|                          FAILOVER DECISION TREE                               |
+==============================================================================+

                            +-------------------+
                            |  INCIDENT         |
                            |  DETECTED         |
                            +--------+----------+
                                     |
                                     v
                            +-------------------+
                            | Is Primary        |
                            | Server Reachable? |
                            +--------+----------+
                                     |
                    +----------------+----------------+
                    |                                 |
                   YES                               NO
                    |                                 |
                    v                                 v
           +----------------+               +----------------+
           | Is PostgreSQL  |               | Check Network  |
           | Service Running|               | Connectivity   |
           +-------+--------+               +-------+--------+
                   |                                |
          +--------+--------+              +--------+--------+
          |                 |              |                 |
         YES               NO             NETWORK          SERVER
          |                 |              DOWN              DOWN
          v                 v              |                 |
    +-----------+    +-----------+         v                 v
    | Check for |    | Restart   |   +-----------+    +-----------+
    | Data      |    | PostgreSQL|   | Wait for  |    | INITIATE  |
    | Corruption|    | Service   |   | Network   |    | FAILOVER  |
    +-----------+    +-----------+   | Recovery  |    +-----------+
          |                |         +-----------+          |
          v                v                                v
    +-----------+    +-----------+                   +-----------+
    | Run       |    | Service   |                   | Promote   |
    | pg_verify |    | Started?  |                   | Replica   |
    +-----------+    +-----+-----+                   | to Primary|
          |                |                         +-----------+
          v           YES  |  NO                          |
    +-----------+     |    |    |                         v
    |Corruption |<----+    +----+                   +-----------+
    | Found?    |          |                        | Update    |
    +-----+-----+          v                        | Connection|
          |          +-----------+                  | Strings   |
     YES  |  NO      | Check Logs|                  +-----------+
          |  |       | for Errors|                        |
          v  v       +-----------+                        v
    +------+ +------+                               +-----------+
    |PITR  | |Normal|                               | Verify    |
    |Restore| |Ops  |                               | Services  |
    +------+ +------+                               +-----------+
```

---

## 6. Recovery Time Comparison Chart

```
+==============================================================================+
|                      RECOVERY TIME COMPARISON CHART                           |
+==============================================================================+

SCENARIO                          RTO                    RECOVERY METHOD
--------------------------------------------------------------------------------

Grafana Failover                  |====|                 Automatic (HAProxy)
                                  0    15 sec

PostgreSQL Replica Promotion      |===========|          Manual Promotion
                                  0    5 min

Point-in-Time Recovery           |======================| pgBackRest PITR
                                  0    30 min

Full Database Restore            |===============================================|
                                  0    2 hours           pgBackRest Full Restore

Complete Infrastructure          |===============================================
                                  0    ========================================|
                                       8 hours           Full DR Procedure


RECOVERY POINT COMPARISON
================================================================================

SCENARIO                          RPO                    DATA PROTECTION
--------------------------------------------------------------------------------

Streaming Replication             |=|                    < 1 minute
                                  0  1 min               (Real-time sync)

WAL Archiving                     |====|                 < 5 minutes
                                  0    5 min             (Continuous archiving)

Daily Differential Backup         |========================|
                                  0    24 hours          (Daily backup)

Weekly Full Backup               |=================================================|
                                  0    7 days            (Weekly backup)
```

---

## 7. Backup Retention Visualization

```
+==============================================================================+
|                       BACKUP RETENTION VISUALIZATION                          |
+==============================================================================+

RETENTION POLICY
================

Full Backups: Keep 2 versions
Differential Backups: Keep 7 versions
WAL Archives: Keep until oldest full backup

STORAGE TIMELINE (4 weeks)
==========================

Week 1          Week 2          Week 3          Week 4
+-------+       +-------+       +-------+       +-------+
|FULL-1 |       |DIFF-7 |       |FULL-2 |       |DIFF-7 |
+-------+       +-------+       +-------+       +-------+
|DIFF-1 |       |DIFF-6 |       |DIFF-1 |       |DIFF-6 |
+-------+       +-------+       +-------+       +-------+
|DIFF-2 |       |DIFF-5 |       |DIFF-2 |       |DIFF-5 |
+-------+       +-------+       +-------+       +-------+
|DIFF-3 |       |DIFF-4 |       |DIFF-3 |       |DIFF-4 |
+-------+       +-------+       +-------+       +-------+
|DIFF-4 |       |DIFF-3 |       |DIFF-4 |       |DIFF-3 |
+-------+       +-------+       +-------+       +-------+
|DIFF-5 |       |DIFF-2 |       |DIFF-5 |       |DIFF-2 |
+-------+       +-------+       +-------+       +-------+
|DIFF-6 |       |DIFF-1 |       |DIFF-6 |       |DIFF-1 |
+-------+       +-------+       +-------+       +-------+


STORAGE CAPACITY PLANNING
=========================

Component               Current     Maximum     Disk Usage
------------------------------------------------------------------------
                        |=====      |           |
Full Backups (x2)       27 GB       52 GB       [========          ] 23%
                        |=====      |           |

                        |====       |           |
Diff Backups (x7)       20 GB       70 GB       [======            ] 19%
                        |====       |           |

                        |==========             |
WAL Archives            50 GB       100 GB      [=============     ] 45%
                        |==========             |

------------------------------------------------------------------------
                        |===============        |
TOTAL                   97 GB       222 GB      [=================] 87%
                        |===============        |

Recommended Action: Monitor when total exceeds 180 GB (81%)
```

---

## 8. High Availability State Diagram

```
+==============================================================================+
|                      HIGH AVAILABILITY STATE DIAGRAM                          |
+==============================================================================+

                         GRAFANA HIGH AVAILABILITY
                         =========================

+-------------------+                           +-------------------+
|                   |                           |                   |
|    SERVER 1       |                           |    SERVER 2       |
|    (PRIMARY)      |                           |    (BACKUP)       |
|                   |                           |                   |
|  +-------------+  |                           |  +-------------+  |
|  |   Grafana   |  |                           |  |   Grafana   |  |
|  |   ACTIVE    |  |                           |  |   STANDBY   |  |
|  +-------------+  |                           |  +-------------+  |
|                   |                           |                   |
+--------+----------+                           +----------+--------+
         |                                                 |
         |              NORMAL OPERATION                   |
         +------------------------+------------------------+
                                  |
                                  v
                         +----------------+
                         |    HAProxy     |
                         |    SERVER 3    |
                         +----------------+
                         | Health Checks  |
                         | Every 5 sec    |
                         +-------+--------+
                                 |
                                 v
                           +-----------+
                           |  TRAFFIC  |
                           |  ROUTING  |
                           +-----------+


STATE TRANSITIONS
=================

+-------------------+       Health Check        +-------------------+
|                   |       Failure (x3)        |                   |
|  NORMAL STATE     +-------------------------->+  FAILOVER STATE   |
|                   |                           |                   |
|  Server 1: ACTIVE |                           |  Server 1: DOWN   |
|  Server 2: STANDBY|                           |  Server 2: ACTIVE |
|                   |                           |                   |
+--------+----------+                           +----------+--------+
         ^                                                 |
         |              Health Check                       |
         |              Success (x2)                       |
         +-------------------------------------------------+
                        RECOVERY STATE


POSTGRESQL REPLICATION STATES
=============================

+---------+     +-----------+     +----------+     +----------+
| PRIMARY |     | STREAMING |     | REPLICA  |     | PROMOTED |
|  MODE   +---->+   MODE    +---->+   MODE   +---->+   MODE   |
+---------+     +-----------+     +----------+     +----------+
     |               |                 |                |
     v               v                 v                v
 +-------+       +-------+         +-------+        +-------+
 | R/W   |       | Sync  |         | R/O   |        | R/W   |
 | Ops   |       | WAL   |         | Ops   |        | Ops   |
 +-------+       +-------+         +-------+        +-------+
```

---

## 9. Disaster Recovery Process Flow

```
+==============================================================================+
|                     DISASTER RECOVERY PROCESS FLOW                            |
+==============================================================================+

PHASE 1: DETECTION AND ASSESSMENT (0-15 minutes)
================================================

+----------+     +------------+     +-------------+     +------------+
| Incident |---->| Automated  |---->| On-Call     |---->| Severity   |
| Occurs   |     | Alert      |     | Engineer    |     | Assessment |
+----------+     +------------+     +-------------+     +------------+
                                                              |
                 +--------------------------------------------+
                 |                    |                       |
                 v                    v                       v
           +-----------+       +-----------+           +-----------+
           | CRITICAL  |       |   HIGH    |           |  MEDIUM   |
           | Immediate |       | 1 Hour    |           | 4 Hours   |
           | Response  |       | Response  |           | Response  |
           +-----------+       +-----------+           +-----------+


PHASE 2: CONTAINMENT (15-30 minutes)
====================================

+------------+     +-------------+     +--------------+     +----------+
| Isolate    |---->| Stop        |---->| Preserve     |---->| Document |
| Affected   |     | Dependent   |     | Evidence/    |     | Actions  |
| Systems    |     | Services    |     | Logs         |     | Taken    |
+------------+     +-------------+     +--------------+     +----------+


PHASE 3: RECOVERY EXECUTION (30 min - 8 hours)
==============================================

                    +-------------------+
                    |   SELECT          |
                    |   RECOVERY        |
                    |   STRATEGY        |
                    +---------+---------+
                              |
         +--------------------+--------------------+
         |                    |                    |
         v                    v                    v
+----------------+   +----------------+   +----------------+
| REPLICA        |   | PITR           |   | FULL           |
| PROMOTION      |   | RECOVERY       |   | RESTORE        |
| (5 min)        |   | (30 min)       |   | (2 hours)      |
+-------+--------+   +-------+--------+   +-------+--------+
        |                    |                    |
        +--------------------+--------------------+
                             |
                             v
                    +-------------------+
                    |   VERIFY          |
                    |   DATA            |
                    |   INTEGRITY       |
                    +-------------------+


PHASE 4: RESTORATION (Variable)
===============================

+------------+     +-------------+     +--------------+     +----------+
| Restore    |---->| Update      |---->| Verify All   |---->| Resume   |
| Services   |     | Connections |     | Services     |     | Normal   |
|            |     | & DNS       |     | Operational  |     | Ops      |
+------------+     +-------------+     +--------------+     +----------+


PHASE 5: POST-INCIDENT (24-48 hours)
====================================

+------------+     +-------------+     +--------------+     +----------+
| Root Cause |---->| Document    |---->| Update       |---->| Lessons  |
| Analysis   |     | Incident    |     | Procedures   |     | Learned  |
|            |     | Report      |     | if Needed    |     | Review   |
+------------+     +-------------+     +--------------+     +----------+
```

---

## 10. Monitoring and Alerting Flow

```
+==============================================================================+
|                      MONITORING AND ALERTING FLOW                             |
+==============================================================================+

DATA COLLECTION
===============

+----------+     +----------+     +----------+
| Server 1 |     | Server 2 |     | Server 3 |
| Metrics  |     | Metrics  |     | Metrics  |
+----+-----+     +----+-----+     +----+-----+
     |                |                |
     |  node_exporter |  node_exporter |  node_exporter
     |  cAdvisor      |                |  cAdvisor
     |  postgres_exp  |                |
     |                |                |
     +----------------+----------------+
                      |
                      v
              +---------------+
              |  Prometheus   |
              |  (Server 1)   |
              |  :9090        |
              +-------+-------+
                      |
                      v
              +---------------+
              |   Grafana     |
              |  Dashboards   |
              |  & Alerts     |
              +---------------+


ALERT THRESHOLDS
================

METRIC                  WARNING         CRITICAL        ACTION
------------------------------------------------------------------------
CPU Usage               > 80%           > 95%           Scale/Investigate
Memory Usage            > 85%           > 95%           Add Memory/Kill Procs
Disk Usage              > 80%           > 90%           Cleanup/Expand
Replication Lag         > 30 sec        > 60 sec        Investigate Network
Backup Age              > 25 hours      > 48 hours      Run Manual Backup
Connection Pool         > 80%           > 95%           Scale Pool/Investigate


ALERT ROUTING
=============

+-------------+     +-------------+     +-------------+
|  CRITICAL   |---->|   PAGE      |---->|  IMMEDIATE  |
|  ALERTS     |     |   ON-CALL   |     |  RESPONSE   |
+-------------+     +-------------+     +-------------+

+-------------+     +-------------+     +-------------+
|   WARNING   |---->|   SLACK     |---->|  NEXT       |
|   ALERTS    |     |   CHANNEL   |     |  BUSINESS   |
+-------------+     +-------------+     |   HOUR      |
                                        +-------------+

+-------------+     +-------------+     +-------------+
|    INFO     |---->|   EMAIL     |---->|  DAILY      |
|   ALERTS    |     |   DIGEST    |     |  REVIEW     |
+-------------+     +-------------+     +-------------+
```

---

## 11. Quick Reference Decision Matrix

```
+==============================================================================+
|                      QUICK REFERENCE DECISION MATRIX                          |
+==============================================================================+

INCIDENT TYPE               FIRST ACTION              RECOVERY METHOD
================================================================================

Primary DB Unreachable      Check Network             Promote Replica
                            |                         |
                            v                         v
                       [ping, ssh]              [pg_ctlcluster promote]

--------------------------------------------------------------------------------

Data Corruption             Stop PostgreSQL           PITR Recovery
                            |                         |
                            v                         v
                       [systemctl stop]         [pgbackrest restore]

--------------------------------------------------------------------------------

Accidental Deletion         Identify Time             PITR + Data Extract
                            |                         |
                            v                         v
                       [check logs]             [restore + pg_dump]

--------------------------------------------------------------------------------

Disk Full                   Identify Usage            Cleanup + Expand
                            |                         |
                            v                         v
                       [du -sh /*]              [expire + clean]

--------------------------------------------------------------------------------

Grafana Down                Check HAProxy             Automatic Failover
                            |                         |
                            v                         v
                       [haproxy stats]          [already handled]

--------------------------------------------------------------------------------

High Replication Lag        Check Network             Restart Replication
                            |                         |
                            v                         v
                       [pg_stat_replication]    [restart replica]

================================================================================
```

---

## Document Revision History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | November 2025 | Infrastructure Team | Initial document |

---

*This visual guide complements the main Backup and Disaster Recovery Plan document.*
