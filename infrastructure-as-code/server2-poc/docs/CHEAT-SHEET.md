# Infrastructure as Code - Cheat Sheet

## Quick Start (First Time)

```bash
# 1. Go to the folder
cd infrastructure-as-code/server2-poc

# 2. Copy and edit config (ONE TIME)
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
notepad terraform/terraform.tfvars  # Edit your settings

# 3. Initialize (ONE TIME)
make init

# 4. Deploy everything
make deploy

# 5. Check it worked
make status
```

---

## Daily Commands

| Command | What It Does | When to Use |
|---------|--------------|-------------|
| `make status` | Check if services are running | Every day |
| `make logs` | View recent logs | When investigating issues |
| `make restart` | Restart all services | After config changes |
| `make backup` | Create backup | Before making changes |

---

## Full Command List

### Deployment
```bash
make deploy         # Full deployment (Terraform + Ansible)
make quick-deploy   # Ansible only (faster)
make terraform-plan # Preview changes
make ansible-dry-run # Test without applying
```

### Operations
```bash
make status         # Service status
make logs           # View logs
make logs-follow    # Live logs (Ctrl+C to exit)
make restart        # Restart services
make stop           # Stop services
make start          # Start services
```

### Maintenance
```bash
make backup         # Create backup
make restore        # Restore from backup
make pull           # Update Docker images
make shell          # SSH into server
make health         # Health check
```

### Testing
```bash
make test           # Test connectivity
make verify         # Verify deployment
make init           # First-time setup
```

### Cleanup
```bash
make clean          # Clean temporary files
make destroy        # Destroy infrastructure (DANGEROUS!)
```

---

## File Locations on Server 2

```
/opt/monitoring/
├── docker-compose.yml       # Services definition
├── config/                  # Configuration files
│   ├── prometheus/
│   │   └── prometheus.yml
│   ├── grafana/
│   └── loki/
├── data/                    # Persistent data
│   ├── prometheus/
│   ├── grafana/
│   └── loki/
└── logs/                    # Log files
```

---

## Access URLs

```
Grafana:          http://74.208.113.3:3000
                  User: admin
                  Pass: (from terraform.tfvars)
                  SSH: root@74.208.113.3

Prometheus:       http://74.208.113.3:9090

Loki:             http://74.208.113.3:3100

Node Exporter:    http://74.208.113.3:9100/metrics

cAdvisor:         http://74.208.113.3:8080
```

---

## Configuration Files

### Main Config
```
terraform/terraform.tfvars   # YOUR settings (passwords, IPs)
```

### Templates
```
ansible/templates/docker-compose.yml.tpl   # Docker services
ansible/templates/prometheus.yml.tpl       # Prometheus config
```

### Variables
```
terraform/variables.tf       # What can be configured
ansible/group_vars/all.yml   # Ansible defaults
```

---

## Troubleshooting

### Problem: Services not starting
```bash
make logs           # Check for errors
make health         # Check Docker health
make restart        # Try restarting
```

### Problem: Can't connect to server
```bash
ssh analysis_server@74.208.113.3    # Test SSH manually
ssh-add ~/.ssh/id_rsa               # Add SSH key
make test                           # Run connectivity test
```

### Problem: Wrong configuration
```bash
# Edit the config
nano terraform/terraform.tfvars

# Redeploy
make deploy
```

### Problem: Need to start over
```bash
make stop                # Stop services
make clean              # Clean files
make deploy             # Deploy fresh
```

---

## What Each Tool Does

| Tool | Purpose | File Location |
|------|---------|---------------|
| **Makefile** | One-command operations | `Makefile` |
| **Terraform** | Provision infrastructure | `terraform/` |
| **Ansible** | Configure servers | `ansible/` |
| **Docker Compose** | Run containers | `ansible/templates/docker-compose.yml.tpl` |

---

## Git Workflow

```bash
# Check what changed
git status

# Commit your changes
git add .
git commit -m "Updated Server 2 IaC config"

# Push to repository
git push
```

---

## Emergency Procedures

### Server Crashed - Need to Rebuild
```bash
make deploy
# Wait 10 minutes
# Done!
```

### Need to Rollback
```bash
make restore        # Restore from backup
# OR
git checkout HEAD~1  # Go back to previous version
make deploy
```

### Everything is Broken
```bash
make backup         # Backup current state (if possible)
make stop           # Stop everything
make clean          # Clean up
make deploy         # Fresh deployment
```

---

## Tips & Tricks

### View specific service logs
```bash
ssh analysis_server@74.208.113.3
cd /opt/monitoring
docker-compose logs grafana
```

### Execute custom command
```bash
make exec CMD="df -h"              # Check disk space
make exec CMD="docker ps"          # List containers
make exec CMD="systemctl status docker"  # Check Docker
```

### Update just Prometheus config
```bash
# Edit template
nano ansible/templates/prometheus.yml.tpl

# Redeploy
make deploy
```

### Check if Prometheus is scraping
```bash
curl http://74.208.113.3:9090/api/v1/targets | jq
```

---

## Common Scenarios

### Scenario 1: Daily Health Check
```bash
make status
# All services should show "Up"
```

### Scenario 2: Service Acting Strange
```bash
make logs           # Check logs
make restart        # Restart services
make verify         # Verify everything works
```

### Scenario 3: Need to Update Config
```bash
nano terraform/terraform.tfvars    # Edit config
make deploy                        # Apply changes
make verify                        # Verify
```

### Scenario 4: Want to Test Changes
```bash
make ansible-dry-run    # Test without applying
# If looks good:
make deploy             # Apply for real
```

---

## Monitoring the Deployment

### While `make deploy` is running:

```bash
# In another terminal, watch the server
ssh analysis_server@74.208.113.3
watch docker ps
```

---

## Variables You Can Change

In `terraform/terraform.tfvars`:

```hcl
server_ip                  # Server IP address
ssh_user                   # SSH username
grafana_admin_password     # Grafana password
prometheus_retention_days  # How long to keep metrics
prometheus_scrape_interval # How often to collect metrics
```

---

## One-Liners for Quick Tasks

```bash
# Quick status check
make status | grep -i "up"

# Count running containers
ssh analysis_server@74.208.113.3 "docker ps -q | wc -l"

# Check disk usage
make exec CMD="df -h | grep /dev"

# Restart just Grafana
make exec CMD="cd /opt/monitoring && docker-compose restart grafana"

# View Prometheus targets
curl -s http://74.208.113.3:9090/api/v1/targets | jq '.data.activeTargets[] | {job: .labels.job, health: .health}'
```