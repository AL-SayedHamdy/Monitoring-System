# Getting Started - Simple Step-by-Step Guide

## What Are We Doing?

We're going to **automate** the setup of Server 2 so that instead of manually typing 100+ commands, you just run **one command** and everything happens automatically.

Think of it like this: Instead of cooking from scratch every time, we're creating a recipe that anyone can follow to make the exact same meal.

## The Big Picture

```
┌─────────────────────────────────────────────────────────┐
│  YOUR LAPTOP (where you run commands)                   │
│                                                          │
│  You type: make deploy                                  │
│            ↓                                             │
│  ┌──────────────────────────────────────────────┐      │
│  │ Magic happens automatically:                  │      │
│  │ • Connects to Server 2 via SSH               │      │
│  │ • Installs Docker                             │      │
│  │ • Configures firewall                         │      │
│  │ • Starts Grafana, Prometheus, etc.            │      │
│  └──────────────────────────────────────────────┘      │
│            ↓                                             │
│  Result: ✓ Server 2 fully set up!                       │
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
# If not installed: https://developer.hashicorp.com/terraform/install

# Check Ansible
ansible --version
# Should show: ansible [core 2.x.x]
# If not installed: pip install ansible

# Check SSH access
ssh analysis_server@74.208.113.3
# Should connect to Server 2
# If not, you need SSH key setup
```

### 2. If tools are missing:

**Install Terraform:**
```bash
# Windows (with Chocolatey)
choco install terraform

# Windows (with Scoop)
scoop install terraform

# Mac
brew install terraform

# Linux
wget https://releases.hashicorp.com/terraform/1.6.0/terraform_1.6.0_linux_amd64.zip
unzip terraform_*.zip
sudo mv terraform /usr/local/bin/
```

**Install Ansible:**
```bash
# Windows (use WSL or pip)
pip install ansible

# Mac
brew install ansible

# Linux
sudo apt install ansible  # Ubuntu/Debian
sudo yum install ansible  # CentOS/RHEL
```

---

## Step 1: Navigate to the Project

```bash
# Go to the monitoring system folder
cd d:/Work/Fandom/GitHub/Monitoring-System

# Enter the IaC directory
cd infrastructure-as-code/server2-poc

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
notepad terraform/terraform.tfvars  # Windows
# OR
nano terraform/terraform.tfvars     # Linux/Mac
```

### What to change in terraform.tfvars:

```hcl
# 1. Server IP (probably correct already)
server_ip = "74.208.113.3"

# 2. SSH user
ssh_user = "root"

# 3. IMPORTANT: Change this password!
grafana_admin_password = "YOUR_SECURE_PASSWORD_HERE"

# 4. Database connection (use your actual password)
postgres_connection_string = "postgresql://postgres:Fandom123%40@217.154.252.167:6432/postgres?sslmode=disable"
# Note: %40 is @ encoded for URL

# 5. Save and close the file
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

Before deploying, let's make sure we can connect to Server 2:

```bash
make test
```

**What this does:**
- Tests SSH connection to Server 2
- Checks if Grafana port is accessible
- Checks if Prometheus port is accessible

**Expected output:**
```
Testing server connectivity...
✓ SSH connection successful
✓ Grafana is accessible
✓ Prometheus is accessible
```

**If this fails:**
- Check your SSH key: `ssh-add ~/.ssh/id_rsa`
- Try manual SSH: `ssh analysis_server@74.208.113.3`
- Check firewall allows your IP

---

## Step 5: Deploy Everything!

This is the magic command:

```bash
make deploy
```

**What happens (automatically):**

```
Starting full deployment of Server 2...

[1/7] Creating backup of current setup...
✓ Backup created

[2/7] Provisioning infrastructure...
✓ Server verified

[3/7] Installing system packages...
✓ Ubuntu updated
✓ Docker installed
✓ Security tools installed

[4/7] Configuring firewall...
✓ UFW rules applied
✓ fail2ban configured

[5/7] Deploying monitoring stack...
✓ Docker Compose file created
✓ Prometheus configured
✓ Grafana configured

[6/7] Starting services...
✓ All containers started

[7/7] Verifying deployment...
✓ All services healthy

✓ Deployment complete!

Access Grafana at: http://74.208.113.3:3000
Access Prometheus at: http://74.208.113.3:9090
```

**This takes about 5-10 minutes.**

---

## Step 6: Verify It Worked

```bash
make status
```

**Expected output:**
```
Checking service status on Server 2...

NAME                STATUS              PORTS
grafana            Up 2 minutes        0.0.0.0:3000->3000/tcp
prometheus         Up 2 minutes        0.0.0.0:9090->9090/tcp
loki               Up 2 minutes        0.0.0.0:3100->3100/tcp
node_exporter      Up 2 minutes        0.0.0.0:9100->9100/tcp
cadvisor           Up 2 minutes        0.0.0.0:8080->8080/tcp
postgres_exporter  Up 2 minutes        0.0.0.0:9187->9187/tcp
```

**All services should show "Up"**

---

## Step 7: Access Your Services

Open your browser:

1. **Grafana**: http://74.208.113.3:3000
   - Username: `admin`
   - Password: (the one you set in terraform.tfvars)

2. **Prometheus**: http://74.208.113.3:9090
   - No login required

3. **Check metrics are being collected**:
   - In Prometheus, search for: `up`
   - You should see all services with value `1`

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

# Update Docker images to latest versions
make pull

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

Let's look at what each tool did:

### 1. Terraform (The Planner)
- **File**: `terraform/main.tf`
- **Job**: "I need a server at 74.208.113.3 with these specs"
- **Output**: Server exists and is accessible

### 2. Ansible (The Worker)
- **File**: `ansible/playbooks/site.yml`
- **Job**: "Install Docker, configure firewall, set up monitoring"
- **Output**: Server is configured and ready

### 3. Docker Compose (The App Manager)
- **File**: `ansible/templates/docker-compose.yml.tpl`
- **Job**: "Run Grafana, Prometheus, and all the monitoring tools"
- **Output**: All services running in containers

### 4. Makefile (The Remote Control)
- **File**: `Makefile`
- **Job**: "One button to orchestrate everything"
- **Output**: You just run `make deploy` and it coordinates all of the above

---

## What Changed on Server 2?

Before running `make deploy`, Server 2 had:
- Manual Docker installation
- Manually created config files
- Manually started containers
- Configuration in your head or scattered notes

After running `make deploy`, Server 2 has:
- Everything in code (version controlled)
- Automated installation
- Reproducible setup
- Can rebuild from scratch anytime

**But the services running are THE SAME!**

---

## Next Steps

### For Learning
1. ✓ You've deployed Server 2 with IaC
2. Try stopping and restarting: `make stop` then `make start`
3. View the logs: `make logs`
4. Make a backup: `make backup`

### For Production
Once you're comfortable with Server 2:
1. Apply the same approach to Server 3 (load balancer)
2. Then apply to Server 1 (most critical)
3. Now all 3 servers are automated!

---

## FAQ

**Q: What if I want to change a configuration?**
```bash
# 1. Edit the config file
nano ansible/templates/prometheus.yml.tpl

# 2. Redeploy
make deploy

# That's it! Changes are applied automatically.
```

**Q: How do I undo everything?**
```bash
# This stops and removes all containers
make stop
ssh analysis_server@74.208.113.3
cd /opt/monitoring
docker-compose down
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

**Q: Can I use this on a brand new server?**
Yes! Just change the IP address in `terraform.tfvars` and run `make deploy`. It works on any server.

**Q: Will this break my current Server 2?**
No! It's designed to work with your existing setup. It will:
- Install missing packages
- Update configurations
- Restart services if needed
- But it won't delete your data

---

## Troubleshooting

### Problem: "command not found: terraform"
**Solution**: Install Terraform (see Prerequisites section above)

### Problem: "Permission denied (publickey)"
**Solution**:
```bash
# Add your SSH key
ssh-add ~/.ssh/id_rsa

# Test connection
ssh analysis_server@74.208.113.3
```

### Problem: "make: command not found"
**Solution**:
- Windows: Install Make via Chocolatey: `choco install make`
- Or use Git Bash (comes with Make)

### Problem: Services won't start
**Solution**:
```bash
# Check Docker is running
make exec CMD="sudo systemctl status docker"

# Check disk space
make exec CMD="df -h"

# View detailed logs
make logs-follow
```

---

## Visual Diagram: Before vs After

### BEFORE (Manual)
```
You → SSH → Server 2 → Type 100 commands → Hope it works → Document nothing
      ↓
   Takes hours, error-prone, hard to repeat
```

### AFTER (IaC)
```
You → make deploy → Everything happens automatically → Documented in code
      ↓
   Takes 10 minutes, reliable, repeatable, documented
```
---

## Quick Reference Card

**Print this and keep it handy:**

```
┌─────────────────────────────────────────┐
│     SERVER 2 IaC QUICK REFERENCE        │
├─────────────────────────────────────────┤
│                                         │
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
│ CREATE BACKUP:                          │
│   make backup                           │
│                                         │
│ SSH TO SERVER:                          │
│   make shell                            │
│                                         │
│ SEE ALL COMMANDS:                       │
│   make help                             │
│                                         │
│ GRAFANA:                                │
│   http://74.208.113.3:3000              │
│   User: admin / Pass: (your password)   │
│                                         │
└─────────────────────────────────────────┘
```

---