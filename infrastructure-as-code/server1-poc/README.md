# Server 1 Infrastructure as Code - Production Primary

This is a complete Infrastructure as Code (IaC) implementation for Server 1 (Production Primary Server).

## Overview

This IaC setup automates the entire deployment of Server 1's production stack using:
- **Terraform**: For VPS configuration via SSH
- **Ansible**: For software installation and configuration
- **Docker Compose**: For container orchestration
- **Make**: For one-command deployment

**Note:** This is configured for existing VPS servers, not cloud providers.

## Quick Start

### Prerequisites

1. **Local tools required:**
   ```bash
   terraform --version  # v1.0+
   ansible --version    # v2.9+
   make --version       # GNU Make 3.81+
   ssh -V              # OpenSSH
   ```

2. **SSH access to Server 1:**
   ```bash
   ssh sayad@217.154.252.167
   ```

### One-Command Deployment

```bash
# First time setup
make init

# Deploy everything
make deploy
```

## What Gets Deployed

### 1. Database Layer
- **PostgreSQL 14** (port 5432) - Primary database
- **pgpool2** (port 6432) - Connection pooling
- **pgBackRest** - Backup and recovery

### 2. Monitoring Stack
- **Grafana** (port 3000) - Dashboards and visualization
- **Prometheus** (port 9090) - Metrics storage
- **Loki** (port 3100) - Log aggregation
- **Node Exporter** (port 9100) - System metrics
- **cAdvisor** (port 8080) - Container metrics
- **PostgreSQL Exporter** (port 9187) - Database metrics

### 3. Configuration
- Streaming replication to Server 3
- pgBackRest scheduled backups
- Prometheus scrape configs
- Grafana datasources
- Firewall rules (UFW)
- fail2ban for SSH protection

## Directory Structure

```
server1-poc/
├── terraform/           # Infrastructure provisioning
│   ├── providers.tf
│   ├── variables.tf
│   ├── main.tf
│   └── terraform.tfvars.example
│
├── ansible/            # Configuration management
│   ├── inventory/      # Server inventory
│   │   └── hosts.yml
│   ├── playbooks/      # Ansible playbooks
│   │   └── site.yml
│   ├── templates/      # Jinja2 templates
│   └── group_vars/     # Group variables
│       └── all.yml
│
├── scripts/            # Helper scripts
├── docs/               # Documentation
├── Makefile            # One-command operations
└── README.md           # This file
```

## Common Commands

### Deployment Commands

```bash
make deploy        # Full deployment (Terraform + Ansible)
make quick-deploy  # Ansible only (for existing server)
make ansible-dry-run  # Dry run
```

### Database Commands

```bash
make psql              # Connect to PostgreSQL
make replication-status  # Check replication to Server 3
make backup-db         # Run pgBackRest backup
```

### Operations Commands

```bash
make status        # Check service status
make logs          # View logs
make logs-follow   # Follow logs
make restart       # Restart services
make health        # Health check
```

### Maintenance Commands

```bash
make backup        # Backup configuration
make restore       # Restore from backup
make shell         # SSH into server
```

## Configuration

### Ansible Variables

Edit `ansible/group_vars/all.yml`:

```yaml
postgresql:
  version: "14"
  max_connections: 200
  shared_buffers: "512MB"

pgpool:
  port: 6432
  num_init_children: 32

pgbackrest:
  retention_full: 2
  retention_diff: 7
```

### Inventory

Edit `ansible/inventory/hosts.yml` to update SSH settings.

## Replication Setup

Server 1 is the primary that replicates to Server 3:

```bash
# Check replication status
make replication-status

# View connected replicas
make exec CMD="sudo -u postgres psql -c 'SELECT * FROM pg_stat_replication;'"
```

## Backup Schedule

pgBackRest is configured with:
- **Full backup**: Sunday 2 AM
- **Differential backup**: Monday-Saturday 2 AM
- **Retention**: 2 full + 7 differential

```bash
# Manual backup
make backup-db

# Check backup status
make exec CMD="sudo -u postgres pgbackrest info"
```

## Troubleshooting

### Database Issues

```bash
# Check PostgreSQL status
make exec CMD="systemctl status postgresql"

# Check pgpool status
make exec CMD="systemctl status pgpool2"

# View PostgreSQL logs
make exec CMD="tail -100 /var/log/postgresql/postgresql-14-main.log"
```

### Monitoring Issues

```bash
# Check container status
make exec CMD="docker compose -f /opt/monitoring/docker-compose.yml ps"

# Restart monitoring stack
make exec CMD="cd /opt/monitoring && docker compose restart"
```

---

**Server IP:** 217.154.252.167
**Role:** Production Primary Database + Monitoring
**Status:** Production Ready