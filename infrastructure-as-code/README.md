# Fandom Monitoring Infrastructure as Code

This directory contains Ansible playbooks and Makefiles for deploying and managing the complete Fandom monitoring infrastructure.

## Infrastructure Overview

| Server | IP | Role | Components |
|--------|------|------|------------|
| Server 1 | 217.154.252.167 | Production Primary | PostgreSQL Primary, pgpool2, pgBackRest, Prometheus, Grafana, Loki, Exporters |
| Server 2 | 74.208.113.3 | Backup Monitoring | Grafana (backup), Prometheus (backup), Loki, Exporters |
| Server 3 | 74.208.234.121 | Replica + Load Balancer | PostgreSQL Replica, pgBackRest, HAProxy, dnsmasq, Exporters |

## Prerequisites

- Ansible 2.9+
- Terraform (optional, for cloud provisioning)
- SSH access to all target servers
- Make

## Directory Structure

```
infrastructure-as-code/
├── README.md
├── server1-poc/
│   ├── Makefile                 # make deploy, make test, etc.
│   └── ansible/
│       ├── inventory/hosts.yml
│       ├── group_vars/all.yml
│       ├── playbooks/site.yml
│       └── templates/
├── server2-poc/
│   ├── Makefile
│   └── ansible/
│       ├── inventory/hosts.yml
│       ├── group_vars/all.yml
│       ├── playbooks/site.yml
│       └── templates/
└── server3-poc/
    ├── Makefile
    └── ansible/
        ├── inventory/hosts.yml
        ├── group_vars/all.yml
        ├── playbooks/site.yml
        └── templates/
```

## Quick Start

### Deploy a Server

```bash
# Server 1 (Production Primary)
cd server1-poc
make deploy

# Server 2 (Backup Monitoring)
cd server2-poc
make deploy

# Server 3 (Replica + Load Balancer)
cd server3-poc
make deploy
```

### Quick Deploy (Ansible only, skip Terraform)

```bash
cd server1-poc
make quick-deploy
```

### Test Connectivity

```bash
cd server1-poc
make test
```

### Dry Run (Check Mode)

```bash
cd server1-poc
make ansible-dry-run
```

## Available Make Commands

Run `make help` in any server directory to see all available commands:

```
  deploy          Full deployment (Terraform + Ansible)
  quick-deploy    Deploy using Ansible only
  test            Test server connectivity
  status          Check service status
  logs            View service logs
  logs-follow     Follow service logs
  restart         Restart all services
  stop            Stop all services
  start           Start all services
  backup          Backup current configuration
  restore         Restore from backup
  verify          Verify deployment
  health          Check health of all services
  shell           SSH into server
  ansible-check   Check Ansible connectivity
  ansible-run     Run Ansible playbook
  ansible-dry-run Dry run Ansible playbook
  init            Initialize everything
```

### Server 1 Additional Commands

```
  backup-db             Backup PostgreSQL using pgBackRest
  psql                  Connect to PostgreSQL
  replication-status    Check replication status
```

### Server 3 Additional Commands

```
  replication-status    Check PostgreSQL replica status
```

## Deployment Order

When deploying from scratch, follow this order:

1. **Server 1** (Primary) - Must be up first
2. **Server 3** (Replica) - Needs Server 1 for pg_basebackup
3. **Server 2** (Backup) - Can scrape metrics from all servers

## Configuration

### Customizing Variables

Edit `ansible/group_vars/all.yml` in each server directory.

### Inventory

Edit `ansible/inventory/hosts.yml` to update:
- IP addresses
- SSH user
- SSH key path

### Secrets

Use Ansible Vault for sensitive data:

```bash
cd server1-poc/ansible
ansible-vault create group_vars/vault.yml
```

Run with vault:

```bash
cd server1-poc
ansible-playbook -i ansible/inventory/hosts.yml ansible/playbooks/site.yml --ask-vault-pass
```

## Verification

After deployment:

```bash
# Check all services
make health

# Test connectivity
make test

# View status
make status
```

## Troubleshooting

```bash
# SSH into server
make shell

# Execute command on server
make exec CMD="systemctl status postgresql"

# View logs
make logs

# Follow logs in real-time
make logs-follow
```

## Support

For issues or questions, refer to:
- [BACKUP-AND-DISASTER-RECOVERY-PLAN.md](../INFRASTRUCTURE-DOCUMENTATION/BACKUP-AND-DISASTER-RECOVERY-PLAN.md)
- [BACKUP-DISASTER-RECOVERY-VISUAL-GUIDE.md](../INFRASTRUCTURE-DOCUMENTATION/BACKUP-DISASTER-RECOVERY-VISUAL-GUIDE.md)