# Getting Started - Server 3 Load Balancer Setup

## What Are We Doing?

We're going to **automate** the setup of Server 3 (Load Balancer + DNS) so that instead of manually configuring HAProxy and dnsmasq, you just run **one command** and everything happens automatically.

## The Big Picture

```
┌─────────────────────────────────────────────────────────┐
│  YOUR LAPTOP (where you run commands)                   │
│                                                          │
│  You type: make deploy                                  │
│            ↓                                             │
│  ┌──────────────────────────────────────────────┐      │
│  │ Magic happens automatically:                  │      │
│  │ • Connects to Server 3 via SSH               │      │
│  │ • Installs HAProxy                            │      │
│  │ • Installs dnsmasq                            │      │
│  │ • Configures firewall                         │      │
│  │ • Sets up load balancing                      │      │
│  │ • Configures DNS records                      │      │
│  └──────────────────────────────────────────────┘      │
│            ↓                                             │
│  Result: ✓ Server 3 fully set up!                       │
└─────────────────────────────────────────────────────────┘
```

---

## Prerequisites (What You Need)

### 1. Check if you have the required tools

Open your terminal and run these commands:

```bash
# Check Terraform
terraform --version
# Should show: Terraform v1.x.x

# Check Ansible
ansible --version
# Should show: ansible [core 2.x.x]

# Check SSH access
ssh root@74.208.234.121
# Should connect to Server 3
```

---

## Step 1: Navigate to the Project

```bash
# Go to the monitoring system folder
cd /mnt/d/Work/Fandom/GitHub/Monitoring-System

# Enter the Server 3 IaC directory
cd infrastructure-as-code/server3-poc

# Check you're in the right place
ls
# You should see: Makefile, terraform/, ansible/, etc.
```

---

## Step 2: Configure Your Settings (ONE TIME ONLY)

### Create your configuration file

```bash
# Copy the example file
cp terraform/terraform.tfvars.example terraform/terraform.tfvars

# Now edit it with your actual values
nano terraform/terraform.tfvars
```

### What to change in terraform.tfvars:

```hcl
# 1. Server IP (probably correct already)
server_ip = "74.208.234.121"

# 2. SSH user
ssh_user = "root"

# 3. IMPORTANT: Change this password!
haproxy_stats_password = "YOUR_SECURE_PASSWORD_HERE"

# 4. Backend servers (should be correct)
server1_ip = "217.154.252.167"
server2_ip = "74.208.113.3"

# 5. DNS domain
dns_domain = "monitoring.local"

# 6. Save and close the file
```

**That's it!** You only need to do this once.

---

## Step 3: Initialize (ONE TIME ONLY)

This prepares everything for first use:

```bash
make init
```

**What this does:**
- Downloads Terraform plugins
- Checks all tools are installed
- Verifies your configuration

**Expected output:**
```
✓ Initializing Terraform...
✓ Checking requirements...
✓ All requirements satisfied
✓ Setup complete! Run 'make deploy' to start.
```

---

## Step 4: Test Connection (Optional but Recommended)

Before deploying, let's make sure we can connect to Server 3:

```bash
make test
```

**What this does:**
- Tests SSH connection to Server 3
- Checks if HAProxy port is accessible
- Checks if HAProxy stats port is accessible

**Expected output:**
```
Testing server connectivity...
✓ SSH connection successful
✓ HAProxy is accessible
✓ HAProxy Stats is accessible
```

---

## Step 5: Deploy Everything!

This is the magic command:

```bash
make deploy
```

**What happens (automatically):**

```
Starting full deployment of Server 3...

[1/7] Creating backup of current setup...
✓ Backup created

[2/7] Provisioning infrastructure...
✓ Server verified

[3/7] Installing system packages...
✓ Ubuntu updated
✓ Security tools installed

[4/7] Configuring firewall...
✓ UFW rules applied
✓ fail2ban configured

[5/7] Installing HAProxy...
✓ HAProxy installed
✓ SSL certificate generated
✓ Configuration uploaded

[6/7] Installing dnsmasq...
✓ dnsmasq installed
✓ DNS records configured

[7/7] Starting services...
✓ All services started

✓ Deployment complete!

Access HAProxy Stats at: http://74.208.234.121:8404
Access Load Balancer at: http://74.208.234.121
```

**This takes about 5-10 minutes.**

---

## Step 6: Verify It Worked

```bash
make status
```

**Expected output:**
```
Checking service status on Server 3...

haproxy.service - HAProxy Load Balancer
     Active: active (running)

dnsmasq.service - dnsmasq DNS server
     Active: active (running)
```

**All services should show "active (running)"**

---

## Step 7: Access Your Services

### 1. HAProxy Statistics Dashboard
Open your browser:
```
http://74.208.234.121:8404
Username: admin
Password: (what you set in terraform.tfvars)
```

You should see:
- Backend servers (Server 1 and Server 2)
- Health status (UP/DOWN)
- Traffic statistics

### 2. Load Balancer
```
http://74.208.234.121
```
This should load Grafana from Server 1 (or Server 2 if Server 1 is down)

### 3. Test DNS
```bash
# From your local machine
dig @74.208.234.121 monitoring.local

# Should return: 74.208.234.121
```

---

## Common Commands You'll Use

### Daily Operations

```bash
# Check if everything is running
make status

# View logs if something is wrong
make logs

# Restart services if needed
make restart
```

### Maintenance

```bash
# Create a backup before making changes
make backup

# Stop services (maintenance window)
make stop

# Start services again
make start
```

### Troubleshooting

```bash
# View live logs (Ctrl+C to exit)
make logs-follow

# Check health of all services
make health

# SSH into the server to investigate
make shell
```

---

## Understanding What Happened

### HAProxy (Load Balancer)
- **Listens on**: Port 80 (HTTP) and 443 (HTTPS)
- **Routes traffic to**:
  - Primary: Server 1 (217.154.252.167:3000)
  - Backup: Server 2 (74.208.113.3:3000)
- **Health checks**: Every 5 seconds
- **Failover time**: ~15 seconds if Server 1 goes down

### dnsmasq (DNS Server)
- **Listens on**: Port 53 (TCP/UDP)
- **Resolves**:
  - monitoring.local → 74.208.234.121
  - grafana.local → 74.208.234.121
  - server1.fandom.local → 217.154.252.167
  - server2.fandom.local → 74.208.113.3
- **Forwards** non-local queries to Google DNS

---

## What Changed on Server 3?

**Before running `make deploy`:**
- Server 3 might have had manual HAProxy config
- Configuration was scattered
- No version control

**After running `make deploy`:**
- Everything in code (version controlled)
- Automated installation
- Reproducible setup
- Can rebuild from scratch anytime

---

## Next Steps

### For Learning
1. ✓ You've deployed Server 3 with IaC
2. Try viewing HAProxy stats: http://74.208.234.121:8404
3. Test failover: Stop Server 1 Grafana and watch traffic switch to Server 2
4. View the logs: `make logs`

### For Production
Once you're comfortable:
1. Update to use real SSL certificates
2. Configure DNS on your local network to use Server 3
3. Add alerting for service failures

---

## FAQ

**Q: What if I want to change HAProxy configuration?**
```bash
# 1. Edit the config template
nano ansible/templates/haproxy.cfg.tpl

# 2. Redeploy
make deploy
```

**Q: How do I test if failover works?**
```bash
# 1. Watch HAProxy stats
# Open: http://74.208.234.121:8404

# 2. Stop Server 1 Grafana
ssh root@217.154.252.167 "systemctl stop grafana"

# 3. Watch traffic switch to Server 2 (takes ~15 seconds)

# 4. Restart Server 1
ssh root@217.154.252.167 "systemctl start grafana"
```

**Q: How do I undo everything?**
```bash
# This stops and removes configurations
make stop
```

**Q: What if something goes wrong?**
```bash
# 1. Check logs
make logs

# 2. Check service status
make status

# 3. Restore from backup
make restore
```

---

## Troubleshooting

### Problem: "command not found: terraform"
**Solution**: Install Terraform (see Prerequisites section)

### Problem: "Permission denied (publickey)"
**Solution**:
```bash
# Add your SSH key
ssh-add ~/.ssh/id_rsa

# Test connection
ssh root@74.208.234.121
```

### Problem: HAProxy not routing traffic
**Solution**:
```bash
# Check backend server health
make exec CMD="curl -I http://217.154.252.167:3000"
make exec CMD="curl -I http://74.208.113.3:3000"

# View HAProxy logs
make logs-follow
```

### Problem: DNS not resolving
**Solution**:
```bash
# Check dnsmasq is running
make exec CMD="systemctl status dnsmasq"

# Test DNS directly
dig @74.208.234.121 monitoring.local
```

---
