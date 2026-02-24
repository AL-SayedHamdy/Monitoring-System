# Getting Started with Server 1 IaC

## Prerequisites

1. **SSH Access**: Ensure you have SSH access to Server 1 as user `sayad` (217.154.252.167)
2. **SSH Key**: Place your private key at `~/.ssh/id_rsa`
3. **Tools**: Install Terraform, Ansible, and Make

## Quick Start

```bash
cd server1-poc

# Initialize
make init

# Test connectivity
make test

# Deploy (dry-run first)
make ansible-dry-run

# Full deployment
make deploy
```

## What Gets Deployed

- PostgreSQL 14 (Primary)
- pgpool2 (Connection pooling)
- pgBackRest (Backups)
- Prometheus + Grafana (Monitoring)
- Node Exporter, cAdvisor, PostgreSQL Exporter

## Configuration Files

- `ansible/group_vars/all.yml` - Main variables
- `ansible/inventory/hosts.yml` - Server inventory
- `terraform/terraform.tfvars` - Terraform variables

## Useful Commands

```bash
make status       # Check service status
make logs         # View logs
make psql         # Connect to PostgreSQL
make health       # Health check
make shell        # SSH into server
```