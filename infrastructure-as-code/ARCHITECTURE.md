# Infrastructure as Code Architecture

## Overview Diagram

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                              YOUR LOCAL MACHINE (WSL Ubuntu)                            │
│                                                                                         │
│   ~/.ssh/                      infrastructure-as-code/                                  │
│   ├── id_rsa          ────────►  ├── server1-poc/                                       │
│   ├── server2_ed25519 ────────►  │   ├── Makefile        ──► make deploy               │
│   └── server3_ed25519 ────────►  │   ├── ansible/        ──► Configuration             │
│                                  │   └── terraform/      ──► Provisioning              │
│                                  ├── server2-poc/                                       │
│                                  │   ├── Makefile                                       │
│                                  │   ├── ansible/                                       │
│                                  │   └── terraform/                                     │
│                                  └── server3-poc/                                       │
│                                      ├── Makefile                                       │
│                                      ├── ansible/                                       │
│                                      └── terraform/                                     │
└─────────────────────────────────────────────────────────────────────────────────────────┘
                    │                         │                         │
                    │ SSH (id_rsa)            │ SSH (server2_ed25519)   │ SSH (server3_ed25519)
                    │ User: sayad             │ User: analysis_server   │ User: root
                    ▼                         ▼                         ▼
┌───────────────────────────┐  ┌───────────────────────────┐  ┌───────────────────────────┐
│      SERVER 1             │  │      SERVER 2             │  │      SERVER 3             │
│   217.154.252.167         │  │    74.208.113.3           │  │   74.208.234.121          │
│   Production Primary      │  │    Backup Monitoring      │  │   Replica + LB + Backup   │
└───────────────────────────┘  └───────────────────────────┘  └───────────────────────────┘
```

## Deployment Flow

```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│              │     │              │     │              │     │              │
│  make init   │────►│ make deploy  │────►│  Terraform   │────►│   Ansible    │
│              │     │              │     │  (optional)  │     │  Playbooks   │
└──────────────┘     └──────────────┘     └──────────────┘     └──────────────┘
                                                                      │
                                                                      ▼
                                          ┌───────────────────────────────────────┐
                                          │         Remote Server                 │
                                          │  • Install packages                   │
                                          │  • Configure services                 │
                                          │  • Deploy Docker containers           │
                                          │  • Set up monitoring                  │
                                          └───────────────────────────────────────┘
```

## Server Architecture

```
                                        INTERNET
                                            │
                                            ▼
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                            SERVER 3 - Load Balancer + Replica                           │
│                                   74.208.234.121                                        │
│                                                                                         │
│    ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐                   │
│    │    HAProxy      │    │    dnsmasq      │    │  PostgreSQL 14  │                   │
│    │   :80, :443     │    │      :53        │    │    (Replica)    │                   │
│    │    :8404        │    │                 │    │     :5432       │                   │
│    └────────┬────────┘    └─────────────────┘    └────────▲────────┘                   │
│             │                                             │                             │
│             │ Load Balance (Grafana only)                 │ Streaming Replication       │
│             │                                             │                             │
│    ┌────────┴────────────────┐                   ┌────────┴────────┐                   │
│    │                         │                   │   pgBackRest    │                   │
│    ▼                         ▼                   │    Backups      │                   │
│  Server 1              Server 2                  └─────────────────┘                   │
│  (Primary)             (Backup)                                                         │
│                                                                                         │
│    ┌─────────────────┐    ┌─────────────────┐                                          │
│    │  node_exporter  │    │    cAdvisor     │    ◄── Metrics exposed to Prometheus    │
│    │     :9100       │    │     :8080       │                                          │
│    └─────────────────┘    └─────────────────┘                                          │
└─────────────────────────────────────────────────────────────────────────────────────────┘
                                            │
              ┌─────────────────────────────┴─────────────────────────────┐
              │                                                           │
              ▼                                                           ▼
┌─────────────────────────────────────────┐     ┌─────────────────────────────────────────┐
│     SERVER 1 - Production Primary       │     │     SERVER 2 - Backup Monitoring        │
│           217.154.252.167               │     │           74.208.113.3                  │
│                                         │     │                                         │
│  ┌─────────────────────────────────┐   │     │  ┌─────────────────────────────────┐   │
│  │      PostgreSQL 14 (Primary)    │   │     │  │         Docker Stack            │   │
│  │            :5432                │───┼─────┼──│  ┌───────────┐  ┌───────────┐   │   │
│  └─────────────────────────────────┘   │     │  │  │  Grafana  │  │Prometheus │   │   │
│                  │                      │     │  │  │  (Backup) │  │  (Backup) │   │   │
│                  ▼                      │     │  │  │   :3000   │  │   :9090   │   │   │
│  ┌─────────────────────────────────┐   │     │  │  └───────────┘  └───────────┘   │   │
│  │           pgpool2               │   │     │  │  ┌───────────┐  ┌───────────┐   │   │
│  │            :6432                │   │     │  │  │   Loki    │  │ Promtail  │   │   │
│  └─────────────────────────────────┘   │     │  │  │   :3100   │  │           │   │   │
│                                         │     │  │  └───────────┘  └───────────┘   │   │
│  ┌─────────────────────────────────┐   │     │  └─────────────────────────────────┘   │
│  │         Docker Stack            │   │     │                                         │
│  │  ┌───────────┐  ┌───────────┐   │   │     │  ┌─────────────────────────────────┐   │
│  │  │  Grafana  │  │Prometheus │   │   │     │  │  node_exporter    cAdvisor      │   │
│  │  │ (Primary) │  │ (Primary) │   │   │     │  │     :9100          :8080        │   │
│  │  │   :3000   │  │   :9090   │   │   │     │  └─────────────────────────────────┘   │
│  │  └───────────┘  └───────────┘   │   │     │                                         │
│  │  ┌───────────┐  ┌───────────┐   │   │     └─────────────────────────────────────────┘
│  │  │   Loki    │  │ cAdvisor  │   │   │
│  │  │   :3100   │  │   :8080   │   │   │
│  │  └───────────┘  └───────────┘   │   │
│  │  ┌───────────┐  ┌───────────┐   │   │
│  │  │  node_    │  │ postgres_ │   │   │
│  │  │ exporter  │  │ exporter  │   │   │
│  │  │   :9100   │  │   :9187   │   │   │
│  │  └───────────┘  └───────────┘   │   │
│  └─────────────────────────────────┘   │
│                                         │
│  ┌─────────────────────────────────┐   │
│  │         pgBackRest              │   │
│  │     (Archive to Server 3)       │   │
│  └─────────────────────────────────┘   │
└─────────────────────────────────────────┘
```

## Data Flow

```
                                    ┌─────────────────┐
                                    │    USERS        │
                                    └────────┬────────┘
                                             │
                                             ▼
                              ┌──────────────────────────────┐
                              │  Server 3 - HAProxy (:80)    │
                              │  monitoring.local            │
                              └──────────────┬───────────────┘
                                             │
                    ┌────────────────────────┴────────────────────────┐
                    │                                                  │
                    ▼ (Primary)                                        ▼ (Backup/Failover)
         ┌─────────────────────┐                            ┌─────────────────────┐
         │  Server 1 Grafana   │                            │  Server 2 Grafana   │
         │      :3000          │                            │      :3000          │
         └──────────┬──────────┘                            └──────────┬──────────┘
                    │                                                  │
                    ▼                                                  ▼
         ┌─────────────────────┐                            ┌─────────────────────┐
         │ Server 1 Prometheus │                            │ Server 2 Prometheus │
         │      :9090          │                            │      :9090          │
         └──────────┬──────────┘                            └──────────┬──────────┘
                    │                                                  │
                    │ Scrapes metrics from:                            │ Scrapes metrics from:
                    ▼                                                  ▼
    ┌───────────────────────────────────┐              ┌───────────────────────────────────┐
    │ • Server 1 node_exporter (:9100)  │              │ • Server 2 node_exporter (:9100)  │
    │ • Server 1 cAdvisor (:8080)       │              │ • Server 2 cAdvisor (:8080)       │
    │ • Server 1 postgres_exporter      │              │ • Server 1 (remote scrape)        │
    │ • Server 3 node_exporter (:9100)  │              │ • Server 3 (remote scrape)        │
    │ • Server 3 cAdvisor (:8080)       │              │                                   │
    └───────────────────────────────────┘              └───────────────────────────────────┘
```

## Database Replication & Backup

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                              DATABASE ARCHITECTURE                                      │
└─────────────────────────────────────────────────────────────────────────────────────────┘

    ┌─────────────────────────────────┐
    │     SERVER 1 - PRIMARY          │
    │                                 │
    │  ┌─────────────────────────┐   │
    │  │   PostgreSQL Primary    │   │
    │  │        :5432            │   │
    │  │                         │   │
    │  │  • Read/Write           │   │
    │  │  • WAL Generation       │   │
    │  │  • wal_level = replica  │   │
    │  └───────────┬─────────────┘   │
    │              │                  │
    │              │ WAL Streaming    │
    │              │                  │
    │  ┌───────────▼─────────────┐   │
    │  │       pgpool2           │   │
    │  │        :6432            │   │
    │  │  • Connection Pooling   │   │
    │  │  • Load Balancing       │   │
    │  └─────────────────────────┘   │
    └──────────────┬──────────────────┘
                   │
                   │ Streaming Replication
                   │ (Async, real-time)
                   │
                   ▼
    ┌─────────────────────────────────┐
    │     SERVER 3 - REPLICA          │
    │                                 │
    │  ┌─────────────────────────┐   │
    │  │   PostgreSQL Replica    │   │
    │  │        :5432            │   │
    │  │                         │   │
    │  │  • Read-Only (Hot       │   │
    │  │    Standby)             │   │
    │  │  • WAL Replay           │   │
    │  │  • Can be promoted      │   │
    │  └───────────┬─────────────┘   │
    │              │                  │
    │              ▼                  │
    │  ┌─────────────────────────┐   │
    │  │      pgBackRest         │   │
    │  │                         │   │
    │  │  • Full Backup (Sun)    │   │
    │  │  • Diff Backup (Daily)  │   │
    │  │  • 2 Full + 7 Diff      │   │
    │  │  • AES-256 Encrypted    │   │
    │  │  • LZ4 Compressed       │   │
    │  │                         │   │
    │  │  /var/lib/pgbackrest/   │   │
    │  └─────────────────────────┘   │
    └─────────────────────────────────┘
```

## IaC Directory Structure

```
infrastructure-as-code/
│
├── README.md                    # Main documentation
├── ARCHITECTURE.md              # This file
│
├── server1-poc/                 # Production Primary Server
│   ├── Makefile                 # make deploy, make test, etc.
│   ├── README.md
│   ├── .gitignore
│   │
│   ├── ansible/
│   │   ├── inventory/
│   │   │   └── hosts.yml        # Server connection details
│   │   ├── group_vars/
│   │   │   └── all.yml          # Variables (versions, configs)
│   │   ├── playbooks/
│   │   │   └── site.yml         # Main playbook
│   │   └── templates/           # Jinja2 config templates
│   │       ├── postgresql-primary.conf.tpl
│   │       ├── pg_hba.conf.tpl
│   │       ├── pgpool.conf.tpl
│   │       ├── pgbackrest-primary.conf.tpl
│   │       ├── docker-compose.yml.tpl
│   │       ├── prometheus.yml.tpl
│   │       └── ...
│   │
│   ├── terraform/               # Optional cloud provisioning
│   │   ├── providers.tf
│   │   ├── variables.tf
│   │   ├── main.tf
│   │   └── terraform.tfvars.example
│   │
│   ├── scripts/
│   │   └── install_docker.sh
│   │
│   └── docs/
│       ├── GETTING-STARTED.md
│       └── CHEAT-SHEET.md
│
├── server2-poc/                 # Backup Monitoring Server
│   └── ... (same structure)
│
└── server3-poc/                 # Replica + Load Balancer
    └── ... (same structure)
```

## Command Reference

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                              MAKEFILE COMMANDS                                          │
└─────────────────────────────────────────────────────────────────────────────────────────┘

 DEPLOYMENT                          OPERATIONS                         DATABASE
 ───────────                         ──────────                         ────────
 make init        Initialize         make status    Service status      make psql        Connect
 make deploy      Full deploy        make logs      View logs           make backup-db   pgBackRest
 make quick-deploy Ansible only      make restart   Restart all         make replication-status
 make ansible-dry-run  Dry run       make health    Health check

 MAINTENANCE                         DEVELOPMENT
 ───────────                         ───────────
 make backup      Config backup      make shell     SSH to server
 make restore     Restore backup     make exec CMD="..." Run command
 make pull        Update images      make verify    Verify deployment
```

## Network Ports

```
┌──────────────────────────────────────────────────────────────────────────────────────┐
│ SERVER        │ PORT  │ SERVICE              │ ACCESS                               │
├───────────────┼───────┼──────────────────────┼──────────────────────────────────────┤
│ Server 1      │ 22    │ SSH                  │ sayad@217.154.252.167                │
│               │ 5432  │ PostgreSQL           │ Internal                             │
│               │ 6432  │ pgpool2              │ Applications connect here            │
│               │ 3000  │ Grafana              │ http://217.154.252.167:3000          │
│               │ 9090  │ Prometheus           │ http://217.154.252.167:9090          │
│               │ 3100  │ Loki                 │ Internal                             │
│               │ 9100  │ node_exporter        │ Metrics endpoint                     │
│               │ 8080  │ cAdvisor             │ Metrics endpoint                     │
│               │ 9187  │ postgres_exporter    │ Metrics endpoint                     │
├───────────────┼───────┼──────────────────────┼──────────────────────────────────────┤
│ Server 2      │ 22    │ SSH                  │ analysis_server@74.208.113.3         │
│               │ 3000  │ Grafana (Backup)     │ http://74.208.113.3:3000             │
│               │ 9090  │ Prometheus (Backup)  │ http://74.208.113.3:9090             │
│               │ 3100  │ Loki                 │ Internal                             │
│               │ 9100  │ node_exporter        │ Metrics endpoint                     │
│               │ 8080  │ cAdvisor             │ Metrics endpoint                     │
├───────────────┼───────┼──────────────────────┼──────────────────────────────────────┤
│ Server 3      │ 22    │ SSH                  │ root@74.208.234.121                  │
│               │ 80    │ HAProxy HTTP         │ http://74.208.234.121                │
│               │ 443   │ HAProxy HTTPS        │ https://74.208.234.121               │
│               │ 8404  │ HAProxy Stats        │ http://74.208.234.121:8404           │
│               │ 53    │ dnsmasq DNS          │ DNS resolver                         │
│               │ 5432  │ PostgreSQL Replica   │ Read-only queries                    │
│               │ 9100  │ node_exporter        │ Metrics endpoint                     │
│               │ 8080  │ cAdvisor             │ Metrics endpoint                     │
└──────────────────────────────────────────────────────────────────────────────────────┘
```

## Failover Scenarios

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                              FAILOVER BEHAVIOR                                          │
└─────────────────────────────────────────────────────────────────────────────────────────┘

SCENARIO 1: Server 1 Grafana Down
─────────────────────────────────
  HAProxy detects failure (3 checks × 5s = 15s)
  ↓
  Traffic automatically routes to Server 2 Grafana
  ↓
  Users experience < 15 second disruption

SCENARIO 2: Server 1 PostgreSQL Down
────────────────────────────────────
  Manual intervention required (prevent split-brain)
  ↓
  Promote Server 3 replica: pg_ctlcluster 14 main promote
  ↓
  Update application connection strings
  ↓
  RTO: ~5 minutes

SCENARIO 3: Data Corruption
───────────────────────────
  Stop PostgreSQL
  ↓
  Restore from pgBackRest: pgbackrest restore --stanza=production
  ↓
  Point-in-time recovery available
  ↓
  RTO: ~2 hours (depending on data size)
```
