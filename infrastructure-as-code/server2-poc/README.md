# Server 2 Infrastructure as Code - Proof of Concept

This is a complete Infrastructure as Code (IaC) implementation for Server 2 (Backup Monitoring Server) that serves as a proof of concept before rolling out to all servers.

## Overview

This IaC setup automates the entire deployment of Server 2's monitoring stack on your existing VPS using:
- **Terraform**: For VPS configuration via SSH
- **Ansible**: For software installation and configuration
- **Docker Compose**: For container orchestration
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

2. **SSH access to Server 2:**
   ```bash
   ssh analysis_server@74.208.113.3
   ```

3. **Credentials configured:**
   - SSH key at `~/.ssh/id_rsa`
   - Database password for monitoring

### One-Command Deployment

```bash
# First time setup
make init

# Deploy everything
make deploy
```

That's it! The entire Server 2 monitoring stack will be deployed automatically.

## What Gets Deployed

### 1. System Configuration
- Ubuntu 22.04 security updates
- Firewall rules (UFW)
- fail2ban for SSH protection
- Docker and Docker Compose
- System monitoring tools (htop, iotop, etc.)

### 2. Monitoring Stack
- **Grafana** (port 3000) - Dashboards and visualization
- **Prometheus** (port 9090) - Metrics storage
- **Loki** (port 3100) - Log aggregation
- **Promtail** - Log shipping
- **Node Exporter** (port 9100) - System metrics
- **cAdvisor** (port 8080) - Container metrics
- **PostgreSQL Exporter** (port 9187) - Database metrics from Server 1

### 3. Configuration
- Prometheus scrape configs for both Server 1 and Server 2
- Grafana datasources (Prometheus and Loki)
- Pre-configured dashboards
- Alert rules
- Log rotation policies

## Directory Structure

```
server2-poc/
├── terraform/           # Infrastructure provisioning
│   ├── providers.tf    # Provider configuration
│   ├── variables.tf    # Input variables
│   ├── main.tf         # Main resources
│   └── terraform.tfvars.example
│
├── ansible/            # Configuration management
│   ├── inventory/      # Server inventory
│   ├── playbooks/      # Ansible playbooks
│   ├── templates/      # Jinja2 templates
│   ├── group_vars/     # Group variables
│   └── host_vars/      # Host-specific variables
│
├── scripts/            # Helper scripts
│   ├── install_docker.sh
│   ├── backup.sh
│   └── restore.sh
│
├── docs/              # Documentation
│   ├── DEPLOYMENT.md
│   ├── OPERATIONS.md
│   └── TROUBLESHOOTING.md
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

### Maintenance Commands

```bash
# Create backup
make backup

# Restore from backup
make restore

# Update Docker images
make pull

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
server_ip              = "74.208.113.3"
ssh_user              = "analysis_server"
grafana_admin_password = "YourSecurePassword"
postgres_connection_string = "postgresql://user:pass@host:port/db"
```

### Ansible Variables

Edit `ansible/group_vars/all.yml`:

```yaml
monitoring_stack:
  grafana_version: "latest"
  prometheus_version: "latest"
  retention_days: 30
```

## Adding to Other Servers

To replicate this setup for Server 1 and Server 3:

### 1. Copy the structure
```bash
cp -r server2-poc server1-poc
cp -r server2-poc server3-poc
```

### 2. Update variables
- Change IP addresses in `terraform/variables.tf`
- Update inventory in `ansible/inventory/hosts.yml`
- Adjust roles and services as needed

### 3. Server-specific modifications

**Server 1 (Primary):**
- Add PostgreSQL database deployment
- Include Redis configuration
- Add master Prometheus federation

**Server 3 (Load Balancer):**
- Add HAProxy configuration
- Include dnsmasq setup
- Configure SSL certificates

## Extending the Infrastructure

### Adding a New Service

1. **Update docker-compose template:**
   ```yaml
   # ansible/templates/docker-compose.yml.tpl
   new_service:
     image: new/service:latest
     ports:
       - "8000:8000"
   ```

2. **Add Terraform variable:**
   ```hcl
   # terraform/variables.tf
   variable "new_service_version" {
     default = "latest"
   }
   ```

3. **Update Ansible playbook:**
   ```yaml
   # ansible/playbooks/tasks/04-monitoring-stack.yml
   - name: Configure new service
     template:
       src: new_service.conf.j2
       dest: /opt/monitoring/config/new_service.conf
   ```

4. **Redeploy:**
   ```bash
   make deploy
   ```

## Migration from Manual Setup

### Phase 1: Import Existing Infrastructure
```bash
# Import existing server to Terraform state
terraform import null_resource.server2_existing server2

# Import Docker containers
docker ps --format "{{.Names}}" | while read container; do
  terraform import docker_container.$container $container
done
```

### Phase 2: Generate Configuration from Existing
```bash
# Export current docker-compose
ssh analysis_server@74.208.113.3 "cd /opt/monitoring && docker-compose config" > docker-compose.existing.yml

# Export Prometheus config
scp analysis_server@74.208.113.3:/opt/monitoring/config/prometheus/prometheus.yml prometheus.existing.yml
```

### Phase 3: Reconcile Differences
- Compare generated configs with existing
- Update templates to match production
- Test in staging environment

## Backup and Recovery

### Automated Backups
```bash
# Schedule daily backups
crontab -e
0 2 * * * cd /path/to/server2-poc && make backup
```

### Manual Backup
```bash
make backup  # Creates timestamped backup in backups/
```

### Restore Process
```bash
make restore  # Interactive restore from backup
```

## Troubleshooting

### Common Issues

**1. SSH Connection Failed**
```bash
# Check SSH key
ssh-add -l
ssh-add ~/.ssh/id_rsa

# Test connection
ssh -v analysis_server@74.208.113.3
```

**2. Terraform State Issues**
```bash
# Refresh state
cd terraform && terraform refresh

# Force unlock
terraform force-unlock <lock-id>
```

**3. Docker Services Not Starting**
```bash
# Check logs
make logs

# Restart Docker daemon
make exec CMD="sudo systemctl restart docker"
```

**4. Prometheus Not Scraping**
```bash
# Check targets
curl http://74.208.113.3:9090/api/v1/targets

# Reload config
curl -X POST http://74.208.113.3:9090/-/reload
```

## Security Considerations

### Current Security Measures
- SSH key-based authentication
- fail2ban enabled
- UFW firewall configured
- Docker containers run as non-root
- Secrets in Ansible Vault

### Recommended Improvements
1. Use HashiCorp Vault for secrets
2. Enable TLS for all services
3. Implement network segmentation
4. Add intrusion detection
5. Regular security updates automation

## CI/CD Integration

### GitLab CI Example
```yaml
# .gitlab-ci.yml
stages:
  - validate
  - plan
  - deploy

validate:
  script:
    - terraform fmt -check
    - terraform validate
    - ansible-playbook --syntax-check

plan:
  script:
    - make terraform-plan

deploy:
  script:
    - make deploy
  only:
    - main
```

### GitHub Actions Example
```yaml
# .github/workflows/deploy.yml
name: Deploy Server 2
on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - name: Deploy
        run: make deploy
```

## Appendix: Complete Command Reference

Run `make help` to see all available commands:

```
Server 2 Infrastructure as Code - Makefile

Usage: make [target]

Targets:
  backup           Backup current configuration
  clean            Clean up temporary files
  deploy           Complete deployment (Terraform + Ansible)
  destroy          Destroy infrastructure (careful!)
  docs             Generate documentation
  exec             Execute command on server
  health           Check health of all services
  help             Show this help message
  init             Initialize everything (first time setup)
  logs             View service logs
  pull             Pull latest Docker images
  restart          Restart all services
  restore          Restore from backup
  shell            SSH into server
  start            Start all services
  status           Check service status
  stop             Stop all services
  test             Test server connectivity
  verify           Verify deployment
```