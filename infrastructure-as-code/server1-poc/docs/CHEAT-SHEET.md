# Server 1 Command Cheat Sheet

## Deployment

| Command | Description |
|---------|-------------|
| `make init` | Initialize Terraform and check requirements |
| `make deploy` | Full deployment (Terraform + Ansible) |
| `make quick-deploy` | Ansible-only deployment |
| `make ansible-dry-run` | Dry run (no changes) |

## Database

| Command | Description |
|---------|-------------|
| `make psql` | Connect to PostgreSQL |
| `make replication-status` | Check replication to Server 3 |
| `make backup-db` | Run pgBackRest backup |

## Operations

| Command | Description |
|---------|-------------|
| `make status` | Check service status |
| `make health` | Health check all services |
| `make logs` | View recent logs |
| `make logs-follow` | Follow logs in real-time |
| `make restart` | Restart all services |
| `make stop` | Stop all services |
| `make start` | Start all services |

## Maintenance

| Command | Description |
|---------|-------------|
| `make backup` | Backup configuration |
| `make restore` | Restore from backup |
| `make pull` | Pull latest Docker images |

## Development

| Command | Description |
|---------|-------------|
| `make shell` | SSH into server |
| `make exec CMD="..."` | Execute command on server |
| `make test` | Test connectivity |
| `make verify` | Verify deployment |

## Direct SSH Commands

```bash
# PostgreSQL status
systemctl status postgresql

# pgpool2 status
systemctl status pgpool2

# Docker containers
docker compose -f /opt/monitoring/docker-compose.yml ps

# pgBackRest backup info
sudo -u postgres pgbackrest info

# Replication status
sudo -u postgres psql -c "SELECT * FROM pg_stat_replication;"
```