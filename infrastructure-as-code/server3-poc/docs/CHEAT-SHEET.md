# Infrastructure as Code - Cheat Sheet (Server 3)

## Quick Start (First Time)

```bash
# 1. Go to the folder
cd infrastructure-as-code/server3-poc

# 2. Copy and edit config (ONE TIME)
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
nano terraform/terraform.tfvars  # Edit your settings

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
```

---

## Access URLs

```
Load Balancer:    http://74.208.234.121
                  https://74.208.234.121

HAProxy Stats:    http://74.208.234.121:8404
                  User: admin
                  Pass: (from terraform.tfvars)

DNS Server:       74.208.234.121:53

SSH:              root@74.208.234.121
```

---

## Configuration Files

### Main Config
```
terraform/terraform.tfvars   # YOUR settings (passwords, IPs)
```

### Templates
```
ansible/templates/haproxy.cfg.tpl   # HAProxy configuration
ansible/templates/dnsmasq.conf.tpl  # DNS configuration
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
make health         # Check service health
make restart        # Try restarting
```

### Problem: Can't connect to server
```bash
ssh root@74.208.234.121         # Test SSH manually
ssh-add ~/.ssh/id_rsa           # Add SSH key
make test                       # Run connectivity test
```

### Problem: Load balancer not routing
```bash
# Check backend servers
make exec CMD="curl -I http://217.154.252.167:3000"
make exec CMD="curl -I http://74.208.113.3:3000"

# View HAProxy logs
make logs-follow
```

### Problem: DNS not working
```bash
# Check dnsmasq
make exec CMD="systemctl status dnsmasq"

# Test DNS query
dig @74.208.234.121 monitoring.local
```

---

## Service Locations on Server 3

```
/etc/haproxy/haproxy.cfg        # HAProxy config
/etc/haproxy/certs/             # SSL certificates
/etc/dnsmasq.d/monitoring.conf  # DNS config
/var/log/haproxy.log            # HAProxy logs
```

---

## What Each Tool Does

| Tool | Purpose | File Location |
|------|---------|---------------|
| **Makefile** | One-command operations | `Makefile` |
| **Terraform** | Provision infrastructure | `terraform/` |
| **Ansible** | Configure servers | `ansible/` |
| **HAProxy** | Load balancing | `/etc/haproxy/` |
| **dnsmasq** | DNS server | `/etc/dnsmasq.d/` |

---

## Testing Failover

```bash
# 1. Open HAProxy stats in browser
http://74.208.234.121:8404

# 2. Stop Server 1 Grafana
ssh root@217.154.252.167 "docker stop grafana"

# 3. Watch HAProxy stats - Server 1 will show DOWN
# Traffic automatically switches to Server 2

# 4. Restart Server 1 Grafana
ssh root@217.154.252.167 "docker start grafana"

# 5. Server 1 will show UP again
# Traffic returns to Server 1
```

---

## HAProxy Backend Status

```bash
# Check HAProxy backends via API
curl -s http://admin:PASSWORD@74.208.234.121:8404/stats\;csv | column -t -s ';'

# Check specific backend
curl http://admin:PASSWORD@74.208.234.121:8404/stats | grep grafana
```

---

## DNS Testing

```bash
# Test DNS resolution
dig @74.208.234.121 monitoring.local
dig @74.208.234.121 server1.fandom.local
dig @74.208.234.121 server2.fandom.local

# Test from Server 3
make exec CMD="nslookup monitoring.local localhost"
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
make exec CMD="journalctl -u haproxy -n 100"
make exec CMD="journalctl -u dnsmasq -n 100"
```

### Execute custom commands
```bash
make exec CMD="df -h"              # Check disk space
make exec CMD="free -h"            # Check memory
make exec CMD="systemctl status haproxy dnsmasq"
```

### Update HAProxy config
```bash
# Edit template
nano ansible/templates/haproxy.cfg.tpl

# Redeploy
make deploy
```

---

## Common Scenarios

### Scenario 1: Daily Health Check
```bash
make status
# All services should show "active"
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

## Maintenance Schedule

### Daily
- `make status` - Quick health check

### Weekly
- `make logs` - Review for errors
- `make backup` - Create backup

### Monthly
- Review HAProxy stats for traffic patterns
- Check disk space
- Update configurations if needed

---

## Variables You Can Change

In `terraform/terraform.tfvars`:

```hcl
server_ip                  # Server IP address
ssh_user                   # SSH username
haproxy_stats_password     # HAProxy stats password
server1_ip                 # Backend Server 1 IP
server2_ip                 # Backend Server 2 IP
lb_algorithm               # Load balancing algorithm
health_check_interval      # Health check interval
dns_domain                 # DNS domain name
```

---

## One-Liners for Quick Tasks

```bash
# Quick status check
make status | grep -i "active"

# Check HAProxy backend status
make exec CMD="echo 'show stat' | socat stdio /run/haproxy/admin.sock"

# Check disk usage
make exec CMD="df -h | grep /dev"

# Restart just HAProxy
make exec CMD="systemctl restart haproxy"

# Restart just dnsmasq
make exec CMD="systemctl restart dnsmasq"

# View real-time HAProxy stats
watch -n 2 'curl -s http://admin:PASSWORD@74.208.234.121:8404/stats\;csv'
```
