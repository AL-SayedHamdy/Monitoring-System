# Server 3 Infrastructure as Code - Replica + Load Balancer

This is a complete Infrastructure as Code (IaC) implementation for Server 3 (PostgreSQL Replica + Load Balancer).

## Overview

This IaC setup automates the entire deployment of Server 3's database replica and load balancing services on your existing VPS using:
- **Terraform**: For VPS configuration via SSH
- **Ansible**: For software installation and configuration
- **PostgreSQL 14**: Streaming replica from Server 1
- **pgBackRest**: Backup repository for database backups
- **HAProxy**: For load balancing Grafana between Server 1 and Server 2
- **dnsmasq**: For local DNS resolution
- **Docker**: For containerized monitoring services
- **Make**: For one-command deployment

**Note:** This is configured for existing VPS servers, not cloud providers.

## Quick Start

### Prerequisites

1. **Local tools required:**
   ```bash
   # Check if installed
   terraform --version  # v1.0+
   ansible --version    # v2.9+
   make --version       # GNU Make 3.81+
   ssh -V              # OpenSSH
   ```

2. **SSH access to Server 3:**
   ```bash
   ssh root@74.208.234.121
   ```

3. **Credentials configured:**
   - SSH key at `~/.ssh/id_rsa`

### One-Command Deployment

```bash
# First time setup
make init

# Deploy everything
make deploy
```

That's it! The entire Server 3 stack (PostgreSQL Replica, pgBackRest, HAProxy, dnsmasq, and exporters) will be deployed automatically.
## What Gets Deployed

### 1. System Configuration
- Ubuntu 22.04 security updates
- Firewall rules (UFW)
- fail2ban for SSH protection
- Docker and Docker Compose
- System monitoring tools (htop, iotop, etc.)

### 2. PostgreSQL 14 (Streaming Replica)
- **Port 5432** - PostgreSQL database
- Hot standby configuration
- Real-time streaming replication from Server 1
- Replication slot: `server3_replica_slot`
- Read-only queries supported

### 3. pgBackRest Backup Repository
- **Location**: `/var/lib/pgbackrest`
- Full backup weekly (Sunday 03:00 UTC)
- Differential backup daily (02:00 UTC)
- 2 full + 7 differential retention
- AES-256-CBC encryption
- LZ4 compression

### 4. HAProxy Load Balancer
- **Port 80** - HTTP load balancer
- **Port 443** - HTTPS load balancer (with SSL)
- **Port 8404** - Statistics dashboard
- Health checks for backend servers (5-second intervals)
- Automatic failover to Server 2 if Server 1 fails

### 5. dnsmasq DNS Server
- **Port 53** (TCP/UDP) - DNS server
- Local domain resolution (*.local)
- DNS records for:
  - monitoring.local → Server 3
  - grafana.local → Server 3
  - server1.fandom.local → Server 1
  - server2.fandom.local → Server 2
  - server3.fandom.local → Server 3

### 6. Monitoring Exporters
- **node_exporter** (port 9100) - System metrics
- **cAdvisor** (port 8080) - Container metrics
- Prometheus-compatible endpoints

### 7. SSL Certificates
- Self-signed SSL certificate for HTTPS
- 10-year validity
- RSA 4096-bit encryption

## Directory Structure

```
server3-poc/
├── terraform/           # Infrastructure provisioning
│   ├── providers.tf    # Provider configuration
│   ├── variables.tf    # Input variables
│   ├── main.tf         # Main resources
│   └── terraform.tfvars.example
│
├── ansible/            # Configuration management
│   ├── inventory/      # Server inventory
│   │   └── hosts.yml
│   ├── playbooks/      # Ansible playbooks
│   │   └── site.yml
│   ├── templates/      # Configuration templates
│   │   ├── postgresql.conf.tpl    # PostgreSQL replica config
│   │   ├── pgbackrest.conf.tpl    # Backup configuration
│   │   ├── haproxy.cfg.tpl        # Load balancer config
│   │   └── dnsmasq.conf.tpl       # DNS server config
│   └── group_vars/     # Group variables
│       └── all.yml
│
├── scripts/           # Helper scripts
│   └── install_docker.sh
│
├── docs/              # Documentation
│   ├── GETTING-STARTED.md
│   └── CHEAT-SHEET.md
│
├── Makefile           # One-command operations
└── README.md          # This file
```

## Common Commands

### Deployment Commands

```bash
# Full deployment (Terraform + Ansible)
make deploy

# Quick deployment (Ansible only, for existing server)
make quick-deploy

# Show what would be deployed (dry run)
make terraform-plan
make ansible-dry-run
```

### Operations Commands

```bash
# Check service status
make status

# View logs
make logs
make logs-follow  # Follow mode

# Restart services
make restart

# Stop/Start services
make stop
make start
```

### Database Commands

```bash
# Check replication status
make replication-status

# Connect to PostgreSQL (read-only)
make psql

# View pgBackRest backup info
make backup-info
```

### Maintenance Commands

```bash
# Create backup
make backup

# Restore from backup
make restore

# SSH into server
make shell
```

### Verification Commands

```bash
# Test connectivity
make test

# Verify deployment
make verify

# Check health
make health
```

## Configuration

### Terraform Variables

Edit `terraform/terraform.tfvars`:

```hcl
server_ip = "74.208.234.121"
ssh_user = "root"
haproxy_stats_password = "YourSecurePassword"
server1_ip = "217.154.252.167"
server2_ip = "74.208.113.3"
```

### Ansible Variables

Edit `ansible/group_vars/all.yml`:

```yaml
postgresql:
  version: "14"
  primary_host: "217.154.252.167"
  replication_slot: "server3_replica_slot"

pgbackrest:
  retention_full: 2
  retention_diff: 7
  compress_type: "lz4"

haproxy:
  algorithm: "roundrobin"
  health_check_interval: "5s"

dnsmasq:
  domain: "monitoring.local"
```

## How It Works

### Database Replication

1. **Server 1** (Primary) generates WAL (Write-Ahead Log) records
2. **Server 3** (Replica) receives WAL in real-time via streaming replication
3. WAL is replayed on replica to keep data synchronized
4. Replica supports read-only queries for load distribution

**Replication monitoring:**
```bash
# Check replication lag
make replication-status

# View on primary (Server 1)
sudo -u postgres psql -c "SELECT * FROM pg_stat_replication;"
```

### Backup Strategy

1. **pgBackRest** on Server 3 manages all backups
2. Backups can be taken from replica (reduces load on primary)
3. WAL archiving ensures point-in-time recovery capability

**Backup schedule:**
- Full backup: Sunday 03:00 UTC
- Differential: Monday-Saturday 02:00 UTC

```bash
# Check backup status
make backup-info

# Manual backup
make exec CMD="sudo -u postgres pgbackrest backup --stanza=production --type=diff"
```

### Load Balancing

1. **User** accesses `http://monitoring.local` or `http://74.208.234.121`
2. **DNS** resolves monitoring.local to 74.208.234.121 (Server 3)
3. **HAProxy** on Server 3 receives the request
4. **Health Check**: HAProxy checks if Server 1 (Primary) is healthy
5. **Route**:
   - If Server 1 is UP → routes to Server 1 Grafana
   - If Server 1 is DOWN → routes to Server 2 Grafana (backup)
6. **Response** is returned to the user

### Automatic Failover

- **Normal**: All traffic goes to Server 1 (Primary)
- **Server 1 Fails**: After 3 failed health checks (~15 seconds), traffic automatically switches to Server 2
- **Server 1 Recovers**: After 2 successful health checks (~10 seconds), traffic returns to Server 1

### DNS Resolution

- Clients query: `monitoring.local`
- dnsmasq responds: `74.208.234.121` (Server 3)
- For non-local domains, dnsmasq forwards to Google DNS (8.8.8.8)

## Accessing Services

### HAProxy Load Balancer
```
HTTP:  http://74.208.234.121
HTTPS: https://74.208.234.121
```

### HAProxy Statistics Dashboard
```
URL: http://74.208.234.121:8404
Username: admin
Password: (from terraform.tfvars)
```

### DNS Server
```
IP: 74.208.234.121
Port: 53
Protocol: TCP/UDP
```

## Troubleshooting

### Problem: Services not starting
```bash
make logs           # Check for errors
make health         # Check service health
make restart        # Try restarting
```

### Problem: Can't connect to server
```bash
ssh root@74.208.234.121      # Test SSH manually
make test                    # Run connectivity test
```

### Problem: Replication lag is high
```bash
# Check replication status
make replication-status

# Check network connectivity to primary
make exec CMD="ping -c 3 217.154.252.167"

# Check PostgreSQL logs
make exec CMD="tail -50 /var/log/postgresql/postgresql-14-main.log"

# Check WAL receiver status
make exec CMD="sudo -u postgres psql -c 'SELECT * FROM pg_stat_wal_receiver;'"
```

### Problem: pgBackRest backup failing
```bash
# Check backup status
make backup-info

# Check connectivity to primary for backup
make exec CMD="sudo -u postgres pgbackrest check --stanza=production"

# View pgBackRest logs
make exec CMD="tail -100 /var/log/pgbackrest/production-backup.log"
```

### Problem: Health checks failing
```bash
# Check if backend servers are reachable
make exec CMD="curl -I http://217.154.252.167:3000"
make exec CMD="curl -I http://74.208.113.3:3000"
```

### Problem: DNS not resolving
```bash
# Check dnsmasq is running
make exec CMD="systemctl status dnsmasq"

# Test DNS query
dig @74.208.234.121 monitoring.local
```

## Quick Reference Card

```
┌─────────────────────────────────────────┐
│   SERVER 3 IaC QUICK REFERENCE          │
├─────────────────────────────────────────┤
│ DEPLOY EVERYTHING:                      │
│   make deploy                           │
│                                         │
│ CHECK STATUS:                           │
│   make status                           │
│                                         │
│ VIEW LOGS:                              │
│   make logs                             │
│                                         │
│ RESTART SERVICES:                       │
│   make restart                          │
│                                         │
│ DATABASE COMMANDS:                      │
│   make replication-status               │
│   make psql                             │
│   make backup-info                      │
│                                         │
│ SSH TO SERVER:                          │
│   make shell                            │
│                                         │
│ HAPROXY STATS:                          │
│   http://74.208.234.121:8404            │
│   User: admin / Pass: (your password)   │
│                                         │
└─────────────────────────────────────────┘
```
