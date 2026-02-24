# PostgreSQL Staging Server Setup - Complete Reference Guide

**Purpose:** Step-by-step guide for setting up a PostgreSQL streaming replication staging server with security hardening.

**Use Case:** Replicate this process on any server to create a secure staging environment with real-time database replication.

**Applies To:** Ubuntu 22.04 LTS, PostgreSQL 14, HAProxy load balancer configurations

**Last Updated:** November 19, 2025

---

## Table of Contents

1. [Overview](#overview)
2. [Prerequisites](#prerequisites)
3. [Phase 1: Pre-Flight Checks and Backups](#phase-1-pre-flight-checks-and-backups)
4. [Phase 2: Server Cleanup](#phase-2-server-cleanup)
5. [Phase 3: Security Hardening](#phase-3-security-hardening)
6. [Phase 4: Prepare Master Server for Replication](#phase-4-prepare-master-server-for-replication)
7. [Phase 5: Set Up PostgreSQL Replication](#phase-5-set-up-postgresql-replication)
8. [Phase 6: Configure Automated Maintenance](#phase-6-configure-automated-maintenance)
9. [Phase 7: Final Verification](#phase-7-final-verification)
10. [Disaster Recovery: Using Staging as Backup](#disaster-recovery-using-staging-as-backup)
11. [Troubleshooting](#troubleshooting)
12. [Rollback Procedures](#rollback-procedures)

---

## Overview

### What This Guide Does

This guide sets up a staging server with:
- PostgreSQL streaming replication (read-only replica from production)
- SSH key-only authentication
- fail2ban intrusion prevention
- Restrictive firewall (PostgreSQL accessible from master only)
- Automatic security updates
- Log rotation
- Health monitoring

### Architecture

```
PRODUCTION SERVER (Master)
     ↓ Streaming WAL (PostgreSQL replication)
STAGING SERVER (Replica)
     - Real-time data replication
     - Read-only database access
     - Can be promoted to master in disaster scenarios
```
### Critical Safety Notes

1. **Always maintain an active SSH session** when modifying SSH configuration
2. **Test SSH key authentication before disabling password auth**
3. **Keep configuration backups** before making changes
4. **Do not interrupt pg_basebackup** - let it complete fully
5. **Verify replication is working** before removing old data
6. **This creates a read-only replica** - writes will fail on staging server

---

## Prerequisites

### Information Needed

1. **Master Server IP:** 217.154.252.167
2. **Staging Server IP:** 74.208.234.121
3. **PostgreSQL Replication User:** replicator
4. **Replication User Password:** ****
5. **SSH Access:** Root access to both servers

### Server Requirements

- Ubuntu 22.04 LTS (commands may differ for other distros)
- Root or sudo access
- Network connectivity between master and staging servers
- Sufficient disk space for database replica

---

## Phase 1: Pre-Flight Checks and Backups

### Step 1.1: Document Current State

Connect to staging server and document everything:

```bash
# Connect to staging server
ssh root@STAGING_SERVER_IP

# Create documentation file
cat > ~/server-before-changes.txt << 'EOF'
=== System State Before Changes ===
Date: $(date)

=== Disk Usage ===
$(df -h)

=== Running Services ===
$(systemctl list-units --type=service --state=running | grep -E "(postgres|pgpool|haproxy|dnsmasq|fail2ban)")

=== PostgreSQL Status ===
$(systemctl status postgresql --no-pager)

=== Firewall Rules ===
$(ufw status numbered)

=== Network Ports ===
$(ss -tulpn | grep LISTEN)
EOF

# View the documentation
cat ~/server-before-changes.txt
```

### Step 1.2: Backup Critical Configurations

Create backup directory and save all configurations:

```bash
# Create backup directory
mkdir -p ~/server-config-backup
cd ~/server-config-backup

# Backup HAProxy configuration (if exists)
if [ -f /etc/haproxy/haproxy.cfg ]; then
    cp /etc/haproxy/haproxy.cfg haproxy.cfg.backup
fi

# Backup dnsmasq configuration (if exists)
if [ -f /etc/dnsmasq.d/monitoring.conf ]; then
    cp /etc/dnsmasq.d/monitoring.conf dnsmasq.conf.backup
fi

# Backup PostgreSQL configurations (if exists)
if [ -d /etc/postgresql/14/main ]; then
    cp /etc/postgresql/14/main/postgresql.conf postgresql.conf.backup
    cp /etc/postgresql/14/main/pg_hba.conf pg_hba.conf.backup
fi

# Backup pgpool configuration (if exists)
if [ -f /etc/pgpool-II/pgpool.conf ]; then
    cp /etc/pgpool-II/pgpool.conf pgpool.conf.backup
fi

# Backup SSH configuration
cp /etc/ssh/sshd_config sshd_config.backup

# Backup firewall rules
ufw status numbered > ufw-rules-before.txt

# List all backups
ls -lh ~/server-config-backup/
```

### Step 1.3: Verify Services to Keep

Identify which services must remain running:

```bash
# Check what services should be preserved
echo "=== Services to Keep Running ==="
systemctl status haproxy --no-pager 2>/dev/null && echo "  - HAProxy: KEEP"
systemctl status dnsmasq --no-pager 2>/dev/null && echo "  - dnsmasq: KEEP"

echo ""
echo "=== Services to Stop/Remove ==="
systemctl status pgpool2 --no-pager 2>/dev/null && echo "  - pgpool2: REMOVE"
systemctl status postgresql --no-pager 2>/dev/null && echo "  - PostgreSQL: WILL BE REINSTALLED"
```

---

## Phase 2: Server Cleanup

### Step 2.1: Check Disk Usage Before Cleanup

```bash
# Check current disk usage
df -h

# Identify largest directories
du -sh /* 2>/dev/null | sort -h | tail -10
du -sh /var/* 2>/dev/null | sort -h | tail -10
du -sh /root/* 2>/dev/null | sort -h | tail -10
```

### Step 2.2: Stop and Disable Old Services

```bash
# Stop pgpool2 (if running)
systemctl stop pgpool2 2>/dev/null
systemctl disable pgpool2 2>/dev/null

# Stop PostgreSQL (will be reinstalled)
systemctl stop postgresql 2>/dev/null

# Verify services stopped
systemctl status pgpool2 --no-pager 2>/dev/null || echo "pgpool2 stopped"
systemctl status postgresql --no-pager 2>/dev/null || echo "PostgreSQL stopped"
```

### Step 2.3: Remove Old PostgreSQL Data

**WARNING:** Only do this if you have backups and the data is replicated elsewhere.

```bash
# Check PostgreSQL data size
du -sh /var/lib/postgresql/ 2>/dev/null

# Backup the old data directory (optional safety measure)
if [ -d /var/lib/postgresql/14/main ]; then
    mv /var/lib/postgresql/14/main /var/lib/postgresql/14/main.backup.original
fi

# Verify old data is moved
ls -la /var/lib/postgresql/14/
```

### Step 2.4: Remove Old Database Backups

```bash
# Check backup directory size
du -sh /root/fandom_backups/ 2>/dev/null
du -sh /root/*backup* 2>/dev/null

# List backup directories
ls -lh /root/fandom_backups/ 2>/dev/null

# Remove old backups (CAUTION: Make sure you have copies elsewhere)
# Uncomment the line below only if you're certain
# rm -rf /root/fandom_backups/

# Alternative: Archive backups before deleting
# tar -czf /root/old-backups-$(date +%Y%m%d).tar.gz /root/fandom_backups/
# Then delete: rm -rf /root/fandom_backups/
```

### Step 2.5: Clean System Logs

```bash
# Clean old journal logs (keep last 3 days)
journalctl --vacuum-time=3d

# Clean old compressed log files
find /var/log -name "*.gz" -mtime +7 -delete
find /var/log -name "*.1" -mtime +7 -delete

# Truncate large log files (if needed)
# Check for large files first
find /var/log -type f -size +100M -exec ls -lh {} \;

# Optional: Truncate specific large log (ONLY if service is stopped)
# truncate -s 0 /var/log/postgresql/postgresql-14-main.log
```

### Step 2.6: Verify Disk Space Freed

```bash
# Check new disk usage
df -h

# Calculate space freed
echo "Space freed from cleanup"
```

### Step 2.7: Verify Critical Services Still Running

```bash
# Verify HAProxy still running
systemctl status haproxy --no-pager
curl -I http://localhost 2>/dev/null | head -1

# Verify dnsmasq still running
systemctl status dnsmasq --no-pager
nslookup monitoring.local 127.0.0.1 2>/dev/null || echo "DNS check skipped"
```

---

## Phase 3: Security Hardening

### Step 3.1: Generate SSH Key Pair (On Local Machine)

**Run these commands on your LOCAL machine, not the server:**

```bash
# Windows (PowerShell or Git Bash):
ssh-keygen -t ed25519 -f ~/.ssh/server_staging_ed25519 -C "staging-server"

# Linux/Mac:
ssh-keygen -t ed25519 -f ~/.ssh/server_staging_ed25519 -C "staging-server"

# This creates:
# - ~/.ssh/server_staging_ed25519 (private key - keep secret)
# - ~/.ssh/server_staging_ed25519.pub (public key - copy to server)

# Display the public key
cat ~/.ssh/server_staging_ed25519.pub
```

### Step 3.2: Add SSH Public Key to Server

**On the staging server:**

```bash
# Create .ssh directory if it doesn't exist
mkdir -p ~/.ssh
chmod 700 ~/.ssh

# Add your public key to authorized_keys
# Replace the key below with your actual public key from Step 3.1
cat >> ~/.ssh/authorized_keys << 'EOF'
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ0GR0UNy06/4ys+MqiY4BvEriskjuWmPBmUgGovfAg/ staging-server
EOF

# Set correct permissions
chmod 600 ~/.ssh/authorized_keys
chown root:root ~/.ssh/authorized_keys

# Verify the key was added
cat ~/.ssh/authorized_keys
```

### Step 3.3: Create SSH Config Alias (On Local Machine)

**On your LOCAL machine:**

```bash
# Windows: Edit C:\Users\YOUR_USERNAME\.ssh\config
# Linux/Mac: Edit ~/.ssh/config

# Add these lines:
cat >> ~/.ssh/config << 'EOF'

# Staging Server
Host staging_server
    HostName STAGING_SERVER_IP
    User root
    IdentityFile ~/.ssh/server_staging_ed25519
    IdentitiesOnly yes
EOF

# Replace STAGING_SERVER_IP with actual IP address

# Set correct permissions (Linux/Mac only)
chmod 600 ~/.ssh/config
```

### Step 3.4: Test SSH Key Authentication

**CRITICAL: Keep your current SSH session open! Open a NEW terminal:**

```bash
# Test SSH key authentication in a NEW terminal
ssh staging_server

# If successful, you should connect without password
# Run a simple command to verify
whoami
hostname

# Exit the test session
exit
```

**If the key authentication works, proceed. If not, troubleshoot before continuing.**

### Step 3.5: Disable Password Authentication

**ONLY do this after Step 3.4 succeeds!**

```bash
# On the staging server:

# Backup SSH config (already done, but double-check)
cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup.$(date +%Y%m%d)

# Disable password authentication
sed -i 's/^#*PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
sed -i 's/^#*PasswordAuthentication no/PasswordAuthentication no/' /etc/ssh/sshd_config

# Disable challenge-response authentication
sed -i 's/^#*ChallengeResponseAuthentication yes/ChallengeResponseAuthentication no/' /etc/ssh/sshd_config

# Set PermitRootLogin to prohibit-password (key-only)
sed -i 's/^#*PermitRootLogin yes/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config
sed -i 's/^#*PermitRootLogin prohibit-password/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config

# Ensure PubkeyAuthentication is enabled
sed -i 's/^#*PubkeyAuthentication no/PubkeyAuthentication yes/' /etc/ssh/sshd_config
sed -i 's/^#*PubkeyAuthentication yes/PubkeyAuthentication yes/' /etc/ssh/sshd_config

# Test SSH configuration for errors
sshd -t

# If no errors, reload SSH service
systemctl reload sshd

# Verify changes
grep -E "^(PasswordAuthentication|PermitRootLogin|PubkeyAuthentication|ChallengeResponseAuthentication)" /etc/ssh/sshd_config
```

**Expected output:**
```
PasswordAuthentication no
PermitRootLogin prohibit-password
PubkeyAuthentication yes
ChallengeResponseAuthentication no
```

### Step 3.6: Install and Configure fail2ban

```bash
# Update package list and install fail2ban
apt-get update
apt-get install -y fail2ban

# Create local configuration file
cat > /etc/fail2ban/jail.local << 'EOF'
[DEFAULT]
# Ban for 24 hours
bantime = 86400
# Check for failures in 10 minute window
findtime = 600
# 3 failures triggers ban
maxretry = 3
# Use UFW for banning
banaction = ufw

[sshd]
enabled = true
port = 22
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
bantime = 86400
findtime = 600
EOF

# Enable fail2ban to start on boot
systemctl enable fail2ban

# Start fail2ban
systemctl start fail2ban

# Check status
systemctl status fail2ban --no-pager

# Check SSH jail status
fail2ban-client status sshd
```

### Step 3.7: Harden Firewall Rules

```bash
# Check current firewall rules
ufw status numbered

# Allow PostgreSQL ONLY from Master Server
# Replace MASTER_SERVER_IP with your actual master server IP
ufw allow from MASTER_SERVER_IP to any port 5432 proto tcp comment 'PostgreSQL from Master'

# Ensure HTTP/HTTPS are allowed (for load balancer if applicable)
ufw allow 80/tcp comment 'HTTP for HAProxy'
ufw allow 443/tcp comment 'HTTPS for HAProxy'

# If there's a public PostgreSQL rule, DELETE it
# First, identify the rule number
ufw status numbered | grep "5432.*Anywhere"
# Then delete by number (example: rule 13)
# ufw delete 13

# Enable UFW if not already enabled
ufw --force enable

# Verify final rules
ufw status numbered
```

**Important:** Verify that PostgreSQL port 5432 is ONLY accessible from master server, not "Anywhere".

### Step 3.8: Configure Automatic Security Updates

```bash
# Install unattended-upgrades
apt-get install -y unattended-upgrades apt-listchanges

# Configure which updates to install automatically
cat > /etc/apt/apt.conf.d/50unattended-upgrades << 'EOF'
Unattended-Upgrade::Allowed-Origins {
    "${distro_id}:${distro_codename}-security";
    "${distro_id}ESMApps:${distro_codename}-apps-security";
    "${distro_id}ESM:${distro_codename}-infra-security";
};
Unattended-Upgrade::AutoFixInterruptedDpkg "true";
Unattended-Upgrade::MinimalSteps "true";
Unattended-Upgrade::Remove-Unused-Kernel-Packages "true";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
Unattended-Upgrade::Automatic-Reboot "false";
EOF

# Enable automatic updates
cat > /etc/apt/apt.conf.d/20auto-upgrades << 'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF

# Test configuration (dry run)
unattended-upgrades --dry-run --debug | head -50
```

### Step 3.9: Verify Security Configuration

```bash
# Check all security services
echo "=== fail2ban Status ==="
systemctl status fail2ban --no-pager | grep -E "(Active|Loaded)"

echo -e "\n=== UFW Status ==="
ufw status verbose | head -20

echo -e "\n=== SSH Configuration ==="
grep -E "^(PasswordAuthentication|PermitRootLogin|PubkeyAuthentication)" /etc/ssh/sshd_config

echo -e "\n=== Unattended Upgrades ==="
systemctl status unattended-upgrades --no-pager | grep -E "(Active|Loaded)"

echo -e "\n=== fail2ban Banned IPs ==="
fail2ban-client status sshd | grep "Banned"
```

---

## Phase 4: Prepare Master Server for Replication

### Step 4.1: Connect to Master Server

```bash
# From local machine, connect to master server
ssh root@MASTER_SERVER_IP
```

### Step 4.2: Check PostgreSQL Configuration

```bash
# Check PostgreSQL version
sudo -u postgres psql -c "SELECT version();"

# Check critical replication settings
sudo -u postgres psql -c "SHOW wal_level;"
sudo -u postgres psql -c "SHOW max_wal_senders;"
sudo -u postgres psql -c "SHOW max_replication_slots;"
sudo -u postgres psql -c "SHOW wal_keep_size;"
```

**Expected values:**
- `wal_level`: replica or logical (NOT minimal)
- `max_wal_senders`: ≥ 3
- `max_replication_slots`: ≥ 3

**If values are incorrect, edit /etc/postgresql/14/main/postgresql.conf and restart PostgreSQL.**

### Step 4.3: Check Replication User

```bash
# Check if replication user exists
sudo -u postgres psql -c "\du" | grep replicator
```

**If replication user doesn't exist, create it:**

```bash
# Create replication user with a strong password
sudo -u postgres psql -c "CREATE USER replicator WITH REPLICATION ENCRYPTED PASSWORD 'YOUR_SECURE_PASSWORD_HERE';"

# Verify user created
sudo -u postgres psql -c "\du replicator"
```

**Save the password securely - you'll need it later.**

### Step 4.4: Configure pg_hba.conf for Staging Server Access

```bash
# Check if staging server is already configured
sudo grep -E "replication|STAGING_SERVER_IP" /etc/postgresql/*/main/pg_hba.conf

# If not found, add replication access for staging server
# Replace STAGING_SERVER_IP with actual IP
echo "host    replication     replicator      STAGING_SERVER_IP/32       scram-sha-256" | sudo tee -a /etc/postgresql/14/main/pg_hba.conf

# Reload PostgreSQL to apply changes
sudo systemctl reload postgresql

# Verify the change
sudo grep replicator /etc/postgresql/*/main/pg_hba.conf
```

### Step 4.5: Verify Replication Readiness

```bash
# Check existing replication slots
sudo -u postgres psql -c "SELECT slot_name, slot_type, active, restart_lsn FROM pg_replication_slots;"

# Check current replication connections
sudo -u postgres psql -c "SELECT pid, usename, application_name, client_addr, state FROM pg_stat_replication;"

# Note: At this point, staging server not yet connected, so results will be empty or show other replicas
```

---

## Phase 5: Set Up PostgreSQL Replication

### Step 5.1: Install PostgreSQL on Staging Server

**Switch back to staging server:**

```bash
ssh staging_server
```

```bash
# Update package list
apt-get update

# Install PostgreSQL 14
apt-get install -y postgresql-14 postgresql-client-14

# Verify installation
sudo -u postgres psql -c "SELECT version();"

# Stop PostgreSQL (we'll reconfigure it)
systemctl stop postgresql

# Check status
systemctl status postgresql --no-pager
```

### Step 5.2: Prepare Data Directory

```bash
# Backup the default PostgreSQL data directory if it exists
if [ -d /var/lib/postgresql/14/main ]; then
    mv /var/lib/postgresql/14/main /var/lib/postgresql/14/main.backup.new
fi

# Verify data directory is empty/gone
ls -la /var/lib/postgresql/14/
```

### Step 5.3: Create .pgpass for Passwordless Replication

```bash
# Create .pgpass file with replicator credentials
# Replace MASTER_SERVER_IP and PASSWORD with actual values
cat > /var/lib/postgresql/.pgpass << 'EOF'
MASTER_SERVER_IP:5432:replication:replicator:YOUR_REPLICATION_PASSWORD
EOF

# Set proper permissions (must be 0600)
chown postgres:postgres /var/lib/postgresql/.pgpass
chmod 0600 /var/lib/postgresql/.pgpass

# Verify
ls -la /var/lib/postgresql/.pgpass
cat /var/lib/postgresql/.pgpass
```

### Step 5.4: Test Connection to Master Server

```bash
# Test replication connection
# Replace MASTER_SERVER_IP with actual IP
sudo -u postgres psql -h MASTER_SERVER_IP -U replicator -d postgres -c "SELECT version();"

# If password is prompted, check .pgpass file
# If connection refused, check firewall on master server
```

**Connection should succeed and show PostgreSQL version.**

### Step 5.5: Run pg_basebackup

**This copies the entire database from master to staging. Time varies based on database size.**

```bash
# Change to postgres home directory
cd /var/lib/postgresql

# Run pg_basebackup
# Replace MASTER_SERVER_IP with actual IP
# Replace STAGING_SERVER_NAME with a descriptive name
sudo -u postgres PGPASSWORD='YOUR_REPLICATION_PASSWORD' pg_basebackup \
  -h MASTER_SERVER_IP \
  -U replicator \
  -D /var/lib/postgresql/14/main \
  -P \
  -v \
  -R \
  -X stream \
  -C \
  -S staging_replica_slot
```

**Flags explained:**
- `-h`: Master server hostname/IP
- `-U`: Replication user
- `-D`: Destination directory (data directory)
- `-P`: Show progress
- `-v`: Verbose output
- `-R`: Write recovery configuration (creates standby.signal and postgresql.auto.conf)
- `-X stream`: Stream WAL during backup
- `-C`: Create replication slot on master
- `-S`: Replication slot name

**Expected output:**
```
pg_basebackup: initiating base backup, waiting for checkpoint to complete
pg_basebackup: checkpoint completed
pg_basebackup: write-ahead log start point: XXX/XXXXXXXX on timeline N
pg_basebackup: starting background WAL receiver
pg_basebackup: created replication slot "staging_replica_slot"
XXXXX/XXXXX kB (100%), 1/1 tablespace
pg_basebackup: write-ahead log end point: XXX/XXXXXXXX
pg_basebackup: syncing data to disk ...
pg_basebackup: base backup completed
```

### Step 5.6: Verify Replica Configuration

```bash
# Check that standby.signal file exists
ls -la /var/lib/postgresql/14/main/standby.signal

# Check auto-generated replication configuration
cat /var/lib/postgresql/14/main/postgresql.auto.conf

# Verify data directory ownership
chown -R postgres:postgres /var/lib/postgresql/14/main
ls -ld /var/lib/postgresql/14/main
```

### Step 5.7: Configure Replica Settings

```bash
# Ensure hot_standby is enabled (allows read queries on replica)
sudo sed -i "s/^#*hot_standby = .*/hot_standby = on/" /etc/postgresql/14/main/postgresql.conf

# Ensure listen_addresses allows connections
sudo sed -i "s/^#*listen_addresses = .*/listen_addresses = '*'/" /etc/postgresql/14/main/postgresql.conf

# Set max_connections to match master
# Replace 400 with the value from master server's max_connections
sudo sed -i "s/^max_connections = .*/max_connections = 400/" /etc/postgresql/14/main/postgresql.conf

# Verify the changes
grep -E "^(hot_standby|listen_addresses|max_connections)" /etc/postgresql/14/main/postgresql.conf
```

### Step 5.8: Create PostgreSQL Configuration Symlinks

```bash
# Ubuntu stores PostgreSQL config in /etc/postgresql, but data directory expects them there
# Create symlinks from data directory to config directory

cd /var/lib/postgresql/14/main

sudo -u postgres ln -sf /etc/postgresql/14/main/postgresql.conf postgresql.conf
sudo -u postgres ln -sf /etc/postgresql/14/main/pg_hba.conf pg_hba.conf
sudo -u postgres ln -sf /etc/postgresql/14/main/pg_ident.conf pg_ident.conf

# Verify symlinks
ls -la /var/lib/postgresql/14/main/*.conf
```

### Step 5.9: Start PostgreSQL Replica

```bash
# Start PostgreSQL using pg_ctlcluster
pg_ctlcluster 14 main start

# Check status
pg_lsclusters

# Check systemd status
systemctl status postgresql@14-main --no-pager
```

**Expected status:** `online,recovery`

### Step 5.10: Verify Replication is Working

**On staging server:**

```bash
# Check if server is in recovery mode (replica)
sudo -u postgres psql -c "SELECT pg_is_in_recovery();"
# Expected: t (true)

# Check replication status
sudo -u postgres psql -c "SELECT status, slot_name, latest_end_lsn, latest_end_time, EXTRACT(EPOCH FROM (now() - latest_end_time))::INT AS lag_seconds FROM pg_stat_wal_receiver;"

# List replicated databases
sudo -u postgres psql -l

# Test read-only access (should work)
sudo -u postgres psql -d postgres -c "SELECT COUNT(*) FROM pg_database;"

# Test write access (should FAIL - read-only replica)
sudo -u postgres psql -d postgres -c "CREATE TABLE test_readonly (id int);"
# Expected error: "cannot execute CREATE TABLE in a read-only transaction"
```

**On master server:**

```bash
# Check active replication connections
sudo -u postgres psql -c "SELECT pid, usename, application_name, client_addr, state, sync_state, sent_lsn, write_lsn, flush_lsn, replay_lsn FROM pg_stat_replication;"

# Check replication slots
sudo -u postgres psql -c "SELECT slot_name, slot_type, active, restart_lsn FROM pg_replication_slots;"
# Should show staging_replica_slot as active
```

**Expected replication status:**
- State: `streaming` or `catchup`
- Lag: <60 seconds (lower is better)
- Slot: active = t (true)

---

## Phase 6: Configure Automated Maintenance

### Step 6.1: Configure PostgreSQL Log Rotation

```bash
# Create logrotate configuration for PostgreSQL
cat > /etc/logrotate.d/postgresql-14 << 'EOF'
/var/log/postgresql/postgresql-14-main.log {
    daily
    rotate 7
    maxsize 100M
    missingok
    notifempty
    compress
    delaycompress
    sharedscripts
    postrotate
        /usr/bin/pg_ctlcluster 14 main reload > /dev/null
    endscript
}
EOF

# Test logrotate configuration
logrotate -d /etc/logrotate.d/postgresql-14
```

### Step 6.2: Create Replication Health Check Script

```bash
# Create health check script
cat > /usr/local/bin/check_replication.sh << 'EOF'
#!/bin/bash
# PostgreSQL Replication Health Check

# Check if PostgreSQL is running
if ! systemctl is-active --quiet postgresql; then
    echo "ERROR: PostgreSQL is not running!"
    exit 1
fi

# Check if in recovery mode (replica)
IN_RECOVERY=$(sudo -u postgres psql -t -c "SELECT pg_is_in_recovery();")
if [[ "$IN_RECOVERY" != *"t"* ]]; then
    echo "ERROR: Not in recovery mode - replication may be broken!"
    exit 1
fi

# Check replication lag
LAG=$(sudo -u postgres psql -t -c "SELECT EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))::INT;" 2>/dev/null)
if [ -z "$LAG" ]; then
    echo "WARNING: Cannot determine replication lag"
    exit 1
fi

if [ "$LAG" -gt 300 ]; then
    echo "WARNING: Replication lag is ${LAG} seconds (>5 minutes)"
    exit 1
elif [ "$LAG" -gt 60 ]; then
    echo "NOTICE: Replication lag is ${LAG} seconds"
else
    echo "OK: Replication healthy, lag: ${LAG} seconds"
fi

exit 0
EOF

# Make script executable
chmod +x /usr/local/bin/check_replication.sh

# Test the script
/usr/local/bin/check_replication.sh
```

### Step 6.3: Schedule Health Checks with Cron

```bash
# Add cron job to run health check every 5 minutes
(crontab -l 2>/dev/null; echo "*/5 * * * * /usr/local/bin/check_replication.sh >> /var/log/replication_check.log 2>&1") | crontab -

# Verify cron job added
crontab -l | grep replication

# Create log file with proper permissions
touch /var/log/replication_check.log
chmod 644 /var/log/replication_check.log
```

### Step 6.4: Remove Old Cron Jobs (if applicable)

```bash
# List current cron jobs
crontab -l

# If there are old backup or pgbackrest cron jobs, remove them
# Edit crontab
crontab -e

# Or remove specific lines programmatically
crontab -l | grep -v "pgbackrest-backup.sh" | crontab -

# Verify cleaned crontab
crontab -l
```

---

## Phase 7: Final Verification

### Step 7.1: Comprehensive System Check

```bash
# Run comprehensive verification
cat > ~/verify-staging-setup.sh << 'EOF'
#!/bin/bash

echo "========================================="
echo "    STAGING SERVER VERIFICATION"
echo "========================================="
echo ""

echo "=== Service Status ==="
systemctl status haproxy --no-pager 2>/dev/null | grep -E "(Active|Loaded)" || echo "HAProxy: Not installed"
systemctl status dnsmasq --no-pager 2>/dev/null | grep -E "(Active|Loaded)" || echo "dnsmasq: Not installed"
systemctl status postgresql --no-pager | grep -E "(Active|Loaded)"
systemctl status fail2ban --no-pager | grep -E "(Active|Loaded)"

echo ""
echo "=== PostgreSQL Cluster Status ==="
pg_lsclusters

echo ""
echo "=== Replication Status ==="
sudo -u postgres psql -c "SELECT pg_is_in_recovery() AS is_replica, pg_last_wal_receive_lsn() AS receive_lsn, pg_last_wal_replay_lsn() AS replay_lsn, EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))::INT AS lag_seconds;" 2>/dev/null

echo ""
echo "=== Database List ==="
sudo -u postgres psql -l | grep -E "(Name|---)" | head -3
sudo -u postgres psql -l | grep -v "template" | tail -5

echo ""
echo "=== Firewall Status ==="
ufw status | grep -E "(Status|5432|22)"

echo ""
echo "=== fail2ban Active Bans ==="
fail2ban-client status sshd 2>/dev/null | grep "Banned" || echo "fail2ban not running"

echo ""
echo "=== Disk Usage ==="
df -h / | tail -1

echo ""
echo "=== Memory Usage ==="
free -h | grep Mem

echo ""
echo "=== Active Cron Jobs ==="
crontab -l 2>/dev/null | grep -v "^#" | grep -v "^$"

echo ""
echo "========================================="
echo "    VERIFICATION COMPLETE"
echo "========================================="
EOF

chmod +x ~/verify-staging-setup.sh
~/verify-staging-setup.sh
```

### Step 7.2: Test Database Connectivity

```bash
# Test read access
sudo -u postgres psql -d postgres -c "SELECT current_database(), current_user, inet_server_addr(), inet_server_port();"

# Count tables in main database (adjust database name as needed)
sudo -u postgres psql -d postgres -c "SELECT COUNT(*) AS table_count FROM pg_tables WHERE schemaname = 'public';"

# Test write protection (should fail)
sudo -u postgres psql -d postgres -c "CREATE TABLE test_write (id int);"
# Expected: ERROR - cannot execute in read-only transaction
```

### Step 7.3: Monitor Replication Lag in Real-Time

```bash
# Watch replication lag every 5 seconds (Ctrl+C to exit)
watch -n 5 'sudo -u postgres psql -t -c "SELECT EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))::INT AS lag_seconds;"'
```

### Step 7.4: Verify on Master Server

**On master server:**

```bash
# Check replication slot is active
sudo -u postgres psql -c "SELECT slot_name, slot_type, active, restart_lsn FROM pg_replication_slots WHERE slot_name = 'staging_replica_slot';"

# Check replication connection
sudo -u postgres psql -c "SELECT client_addr, state, sync_state, sent_lsn, write_lsn, replay_lsn, EXTRACT(EPOCH FROM (now() - reply_time))::INT AS lag_sec FROM pg_stat_replication WHERE application_name = '14/main';"
```

---

## Disaster Recovery: Using Staging as Backup

### Overview

This section explains how to use Server 3 (staging replica) as a backup if Server 1 (production master) fails or loses data. The staging server can be promoted to become the new master database server.

### Disaster Scenarios

**Scenario A:** Server 1 is completely down (hardware failure, network issue)
**Scenario B:** Server 1 data is corrupted or lost
**Scenario C:** Server 1 needs emergency maintenance

### Critical Warning

**BEFORE PROMOTING STAGING TO MASTER:**

1. Verify Server 1 is truly down (not just temporarily unreachable)
2. Ensure no split-brain scenario (two masters writing data)
3. Document the decision and timeline
4. Notify all stakeholders
5. Have rollback plan ready

**ONCE STAGING IS PROMOTED:**
- It becomes a read-write master
- You cannot easily revert without data loss
- Original replication relationship is broken
- Server 1 must be reconfigured as replica after recovery

---

### Phase 1: Detect and Verify Server 1 Failure

**Step 1.1: Check Server 1 Status**

Run these commands from your local machine or any accessible server:

```bash
# Test if Server 1 is reachable
ping -c 5 217.154.252.167

# Test SSH connectivity
ssh -o ConnectTimeout=10 sayad@217.154.252.167 "echo 'Server 1 is UP'"

# Test PostgreSQL connectivity
psql -h 217.154.252.167 -U postgres -d postgres -c "SELECT current_timestamp;" 2>&1

# Test pgpool2 connectivity (if using)
psql -h 217.154.252.167 -p 6432 -U postgres -d postgres -c "SELECT current_timestamp;" 2>&1
```

**Step 1.2: Check Server 3 Replication Status**

```bash
# Connect to Server 3 (staging)
ssh sayad@74.208.234.121

# Check if replication is lagging
sudo -u postgres psql -c "SELECT
    pg_is_in_recovery() AS is_replica,
    EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))::INT AS lag_seconds,
    pg_last_wal_receive_lsn() AS last_receive_lsn,
    pg_last_wal_replay_lsn() AS last_replay_lsn;"

# Check WAL receiver status
sudo -u postgres psql -c "SELECT status, conninfo, latest_end_time FROM pg_stat_wal_receiver;"
```

**Step 1.3: Document Current State**

```bash
# Create incident documentation
cat > ~/disaster-recovery-$(date +%Y%m%d-%H%M%S).txt << EOF
=== DISASTER RECOVERY INCIDENT ===
Date/Time: $(date)
Initiated By: $(whoami)
Reason: [DESCRIBE WHY SERVER 1 IS DOWN]

=== Server 1 Status ===
Ping: [RESULT]
SSH: [RESULT]
PostgreSQL: [RESULT]

=== Server 3 Status ===
$(sudo -u postgres psql -t -c "SELECT 'Replication Lag: ' || EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))::INT || ' seconds'")
$(sudo -u postgres psql -t -c "SELECT 'Last Replay: ' || pg_last_xact_replay_timestamp()")

=== Decision ===
Promote Server 3 to Master: [YES/NO]
Approved By: [NAME]
Time of Promotion: [TO BE FILLED]
EOF

cat ~/disaster-recovery-$(date +%Y%m%d-%H%M%S).txt
```

---

### Phase 2: Promote Server 3 to Master

**Step 2.1: Stop Application Connections**

**CRITICAL:** Before promoting, stop all applications from connecting to databases:

```bash
# On application servers, stop services
# Example commands (adjust for your setup):
# systemctl stop your-app-service
# systemctl stop pgpool2  # If running
# docker stop your-app-container  # If using Docker

# Verify no active connections to Server 1
# (If Server 1 is accessible)
ssh sayad@217.154.252.167 "sudo -u postgres psql -c \"SELECT count(*) FROM pg_stat_activity WHERE datname != 'postgres';\""
```

**Step 2.2: Wait for Replication to Catch Up**

```bash
# On Server 3, monitor lag until it's minimal
watch -n 2 'sudo -u postgres psql -t -c "SELECT EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))::INT AS lag_seconds;"'

# Wait until lag is 0 or has stopped decreasing
# Press Ctrl+C when ready
```

**Step 2.3: Promote Server 3 to Master**

```bash
# On Server 3 (staging), promote to master
sudo -u postgres pg_ctlcluster 14 main promote

# OR use PostgreSQL command directly
# sudo -u postgres /usr/lib/postgresql/14/bin/pg_ctl promote -D /var/lib/postgresql/14/main
```

**Expected output:**
```
server promoting
```

**Step 2.4: Verify Promotion Successful**

```bash
# Check if server is now a master (not in recovery)
sudo -u postgres psql -c "SELECT pg_is_in_recovery();"
# Expected: f (false - no longer in recovery)

# Verify write capability (should succeed)
sudo -u postgres psql -d postgres -c "CREATE TABLE promotion_test_$(date +%Y%m%d%H%M%S) (id int, promoted_at timestamp DEFAULT current_timestamp);"

# Verify table was created
sudo -u postgres psql -d postgres -c "\dt promotion_test_*"

# Clean up test table
sudo -u postgres psql -d postgres -c "DROP TABLE promotion_test_$(date +%Y%m%d%H%M%S);"
```

**Step 2.5: Remove Replication Configuration**

```bash
# Stop WAL receiver (no longer needed)
# This happens automatically after promotion

# Remove standby.signal file (if exists)
sudo rm -f /var/lib/postgresql/14/main/standby.signal

# Check postgresql.auto.conf for replication settings
cat /var/lib/postgresql/14/main/postgresql.auto.conf

# Optional: Clean up replication settings from postgresql.auto.conf
sudo -u postgres tee /var/lib/postgresql/14/main/postgresql.auto.conf > /dev/null << 'EOF'
# Promoted to master on $(date)
# Original replication settings removed
EOF

# Reload PostgreSQL configuration
sudo systemctl reload postgresql@14-main
```

---

### Phase 3: Reconfigure Applications to Use Server 3

**Step 3.1: Update Application Database Connection Strings**

**For applications connecting directly to PostgreSQL:**

```bash
# Old connection string (Server 1):
# Host: 217.154.252.167
# Port: 5432

# New connection string (Server 3):
# Host: 74.208.234.121
# Port: 5432

# Example configuration file updates:
# Update database.yml, .env, config.php, etc.

# Example .env file:
DB_HOST=74.208.234.121
DB_PORT=5432
DB_NAME=your_database
DB_USER=your_user
DB_PASSWORD=your_password
```

**Step 3.2: Update pgpool2 Configuration (If Using)**

If you have pgpool2 running on another server:

```bash
# Connect to pgpool2 server
ssh pgpool-server

# Edit pgpool2 configuration
sudo nano /etc/pgpool2/pgpool.conf

# Update backend server configuration:
# Find the backend0 section and change:
backend_hostname0 = '74.208.234.121'  # Changed from 217.154.252.167
backend_port0 = 5432
backend_weight0 = 1
backend_data_directory0 = '/var/lib/postgresql/14/main'

# If you had multiple backends, comment out or remove the old Server 1 entry

# Restart pgpool2
sudo systemctl restart pgpool2

# Verify pgpool2 is connecting to new master
sudo pcp_node_info -h localhost -U pgpool -n 0
```

**Step 3.3: Update HAProxy Configuration (If Using)**

```bash
# On HAProxy server (or Server 3 if HAProxy is on same server)
sudo nano /etc/haproxy/haproxy.cfg

# Update PostgreSQL backend section:
backend postgresql_backend
    mode tcp
    balance roundrobin
    option tcp-check

    # Comment out or remove old Server 1
    # server server1 217.154.252.167:5432 check

    # Update to use Server 3
    server server3 74.208.234.121:5432 check

# Test configuration
sudo haproxy -c -f /etc/haproxy/haproxy.cfg

# Reload HAProxy
sudo systemctl reload haproxy

# Verify
curl http://localhost:8404/stats
```

**Step 3.4: Update DNS Records (If Using)**

```bash
# If using dnsmasq on Server 3
sudo nano /etc/dnsmasq.d/monitoring.conf

# Update database DNS entry
address=/db.monitoring.local/74.208.234.121

# Restart dnsmasq
sudo systemctl restart dnsmasq

# Verify DNS resolution
nslookup db.monitoring.local 127.0.0.1
```

**Step 3.5: Restart Applications**

```bash
# On application servers, start services
# Example commands (adjust for your setup):
# systemctl start your-app-service
# docker start your-app-container

# Verify applications can connect
# Check application logs for database connection success
```

---

### Phase 4: Verify Everything is Working

**Step 4.1: Test Database Connectivity**

```bash
# From application server or local machine
psql -h 74.208.234.121 -U your_user -d your_database -c "SELECT current_timestamp, current_database(), inet_server_addr();"

# Verify write operations work
psql -h 74.208.234.121 -U your_user -d your_database -c "CREATE TABLE failover_test (id serial, created_at timestamp DEFAULT now()); INSERT INTO failover_test DEFAULT VALUES; SELECT * FROM failover_test; DROP TABLE failover_test;"
```

**Step 4.2: Monitor Application Performance**

```bash
# Check active connections on new master (Server 3)
ssh sayad@74.208.234.121

sudo -u postgres psql -c "SELECT count(*) AS active_connections, state, wait_event_type FROM pg_stat_activity GROUP BY state, wait_event_type;"

# Monitor query performance
sudo -u postgres psql -c "SELECT pid, usename, application_name, client_addr, state, query FROM pg_stat_activity WHERE state != 'idle' ORDER BY query_start;"

# Check for slow queries
sudo -u postgres psql -c "SELECT pid, now() - query_start AS duration, query FROM pg_stat_activity WHERE state = 'active' AND now() - query_start > interval '5 seconds' ORDER BY duration DESC;"
```

**Step 4.3: Monitor System Resources**

```bash
# Check CPU and memory
htop

# Check disk I/O
iostat -x 5 3

# Check disk space
df -h

# Monitor PostgreSQL logs
tail -f /var/log/postgresql/postgresql-14-main.log
```

---

### Phase 5: Restore Server 1 (When Available)

When Server 1 is back online and you want to restore the replication setup:

**Step 5.1: Prepare Server 1 as New Replica**

```bash
# Connect to Server 1 (when it's back online)
ssh sayad@217.154.252.167

# Stop PostgreSQL
sudo systemctl stop postgresql

# Backup old data (optional safety)
sudo mv /var/lib/postgresql/14/main /var/lib/postgresql/14/main.backup.failed

# Create .pgpass for replication from Server 3
sudo -u postgres tee /var/lib/postgresql/.pgpass > /dev/null << 'EOF'
74.208.234.121:5432:replication:replicator:YOUR_REPLICATION_PASSWORD
EOF

sudo chmod 0600 /var/lib/postgresql/.pgpass
sudo chown postgres:postgres /var/lib/postgresql/.pgpass
```

**Step 5.2: Configure Server 3 as New Master**

```bash
# On Server 3 (now the master), ensure it's configured for replication

# Edit postgresql.conf
sudo nano /etc/postgresql/14/main/postgresql.conf

# Ensure these settings are correct:
wal_level = replica
max_wal_senders = 10
max_replication_slots = 10
wal_keep_size = 1GB

# Add Server 1 to pg_hba.conf
echo "host    replication     replicator      217.154.252.167/32       scram-sha-256" | sudo tee -a /etc/postgresql/14/main/pg_hba.conf

# Reload PostgreSQL
sudo systemctl reload postgresql@14-main

# Verify replication user exists
sudo -u postgres psql -c "\du replicator"

# If replication user doesn't exist, create it
# sudo -u postgres psql -c "CREATE USER replicator WITH REPLICATION ENCRYPTED PASSWORD 'YOUR_SECURE_PASSWORD';"
```

**Step 5.3: Run pg_basebackup on Server 1**

```bash
# On Server 1, replicate from Server 3 (now master)
cd /var/lib/postgresql

sudo -u postgres PGPASSWORD='YOUR_REPLICATION_PASSWORD' pg_basebackup \
  -h 74.208.234.121 \
  -U replicator \
  -D /var/lib/postgresql/14/main \
  -P \
  -v \
  -R \
  -X stream \
  -C \
  -S server1_replica_slot

# This will take time depending on database size
```

**Step 5.4: Configure and Start Server 1 as Replica**

```bash
# Ensure hot_standby is enabled
sudo sed -i "s/^#*hot_standby = .*/hot_standby = on/" /etc/postgresql/14/main/postgresql.conf

# Create config symlinks
cd /var/lib/postgresql/14/main
sudo -u postgres ln -sf /etc/postgresql/14/main/postgresql.conf postgresql.conf
sudo -u postgres ln -sf /etc/postgresql/14/main/pg_hba.conf pg_hba.conf
sudo -u postgres ln -sf /etc/postgresql/14/main/pg_ident.conf pg_ident.conf

# Fix permissions
sudo chown -R postgres:postgres /var/lib/postgresql/14/main

# Start PostgreSQL
sudo pg_ctlcluster 14 main start

# Verify it's in recovery mode (replica)
sudo -u postgres psql -c "SELECT pg_is_in_recovery();"
# Expected: t (true)

# Check replication status
sudo -u postgres psql -c "SELECT status, slot_name, latest_end_lsn FROM pg_stat_wal_receiver;"
```

**Step 5.5: Verify Replication from Server 3 to Server 1**

```bash
# On Server 3 (master), check replication status
sudo -u postgres psql -c "SELECT client_addr, state, sync_state, sent_lsn, write_lsn, replay_lsn FROM pg_stat_replication;"

# Should show Server 1 (217.154.252.167) as active replica

# Check replication slot
sudo -u postgres psql -c "SELECT slot_name, slot_type, active FROM pg_replication_slots WHERE slot_name = 'server1_replica_slot';"
```

**Step 5.6: Optional - Switch Back to Original Setup**

If you want Server 1 to be the master again (only if safe to do so):

**WARNING:** This requires another failover and will cause brief downtime.

```bash
# 1. Stop applications
# 2. Wait for Server 1 replica to catch up completely (0 lag)
# 3. Promote Server 1 back to master
ssh sayad@217.154.252.167
sudo -u postgres pg_ctlcluster 14 main promote

# 4. Demote Server 3 back to replica (rebuild with pg_basebackup from Server 1)
# 5. Update all application connection strings back to Server 1
# 6. Restart applications
```

---

### Phase 6: Post-Recovery Actions

**Step 6.1: Update Documentation**

```bash
# Update server inventory documentation
# Record the failover event, timeline, and current configuration

# Create incident report
cat > ~/disaster-recovery-report-$(date +%Y%m%d).txt << EOF
=== DISASTER RECOVERY REPORT ===

Incident Date: $(date)
Duration: [START TIME] to [END TIME]

Initial Problem:
[Describe what happened to Server 1]

Actions Taken:
1. Detected Server 1 failure at [TIME]
2. Verified Server 3 replication status
3. Promoted Server 3 to master at [TIME]
4. Updated application configurations
5. Verified all services operational at [TIME]

Current Status:
- Server 3 (74.208.234.121): Production Master
- Server 1 (217.154.252.167): [DOWN / Replica / Being Restored]

Applications Status:
- [App 1]: Operational
- [App 2]: Operational
- [App 3]: Operational

Lessons Learned:
[What went well, what could be improved]

Next Steps:
[Plans for Server 1 restoration, monitoring, etc.]
EOF
```

**Step 6.2: Enhanced Monitoring**

```bash
# Add monitoring for the new master (Server 3)
# Update alerting to monitor Server 3 as primary

# Add replication monitoring (if Server 1 is now replica)
cat > /usr/local/bin/check_replication_health.sh << 'EOF'
#!/bin/bash
# Check replication health for both servers

echo "=== Master Server 3 Status ==="
ssh sayad@74.208.234.121 "sudo -u postgres psql -t -c \"SELECT 'Active Replicas: ' || count(*) FROM pg_stat_replication;\""

echo "=== Replica Server 1 Status ==="
ssh sayad@217.154.252.167 "sudo -u postgres psql -t -c \"SELECT 'Replication Lag: ' || EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))::INT || ' seconds';\""
EOF

chmod +x /usr/local/bin/check_replication_health.sh

# Schedule monitoring
(crontab -l 2>/dev/null; echo "*/5 * * * * /usr/local/bin/check_replication_health.sh >> /var/log/replication_monitor.log 2>&1") | crontab -
```

**Step 6.3: Review and Update Disaster Recovery Plan**

```bash
# Document what worked and what didn't
# Update runbooks with actual timelines
# Schedule DR drill to practice the process
# Review and update escalation procedures
```

---

### Emergency Rollback

**If promotion of Server 3 fails or causes problems:**

```bash
# 1. If Server 1 is still running as master
#    - No action needed, revert application connections to Server 1
#    - Server 3 will continue replicating normally

# 2. If Server 1 is down but promotion of Server 3 fails
#    - Investigate error messages
#    - Check PostgreSQL logs: tail -100 /var/log/postgresql/postgresql-14-main.log
#    - Verify disk space: df -h
#    - Verify permissions: ls -la /var/lib/postgresql/14/main/

# 3. If applications can't connect after promotion
#    - Verify firewall rules allow connections to Server 3
sudo ufw status | grep 5432

#    - Verify pg_hba.conf allows application connections
sudo grep -v "^#" /etc/postgresql/14/main/pg_hba.conf | grep -v "^$"

#    - Check PostgreSQL is listening
sudo netstat -tlnp | grep 5432

#    - Check application connection strings are correct
```

---

### Best Practices

**Before Disaster:**
1. Regularly test database connectivity to both servers
2. Monitor replication lag continuously
3. Document all connection strings and configurations
4. Practice disaster recovery procedures annually
5. Keep this documentation updated

**During Disaster:**
1. Don't panic - follow the documented steps
2. Document every action taken
3. Communicate status to stakeholders
4. Take screenshots or save command outputs
5. Have a second person review critical commands

**After Disaster:**
1. Conduct post-mortem analysis
2. Update disaster recovery documentation
3. Fix root causes if possible
4. Improve monitoring and alerting
5. Train team on lessons learned

---

### Quick Reference Commands

**Check if Server 1 is down:**
```bash
ssh sayad@217.154.252.167 "systemctl status postgresql"
```

**Check Server 3 replication lag:**
```bash
ssh sayad@74.208.234.121 "sudo -u postgres psql -t -c \"SELECT EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))::INT;\""
```

**Promote Server 3 to master:**
```bash
ssh sayad@74.208.234.121 "sudo -u postgres pg_ctlcluster 14 main promote"
```

**Verify Server 3 is master:**
```bash
ssh sayad@74.208.234.121 "sudo -u postgres psql -t -c \"SELECT pg_is_in_recovery();\""
# Should return: f
```

**Test write access:**
```bash
ssh sayad@74.208.234.121 "sudo -u postgres psql -c \"SELECT now();\""
```

---

## Troubleshooting

### Problem: pg_basebackup Fails

**Error:** "could not connect to server"

**Solution:**
```bash
# On master server, verify pg_hba.conf entry
sudo grep replicator /etc/postgresql/*/main/pg_hba.conf

# Verify firewall allows connection
sudo ufw status | grep 5432

# Test connection from staging server
telnet MASTER_SERVER_IP 5432
```

**Error:** "replication slot already exists"

**Solution:**
```bash
# On master server, drop existing slot
sudo -u postgres psql -c "SELECT pg_drop_replication_slot('staging_replica_slot');"

# Retry pg_basebackup without -C flag
```

### Problem: PostgreSQL Won't Start After pg_basebackup

**Error:** "max_connections too low"

**Solution:**
```bash
# Check error in logs
tail -100 /var/lib/postgresql/14/main/log/postgresql-*.log

# If error mentions max_connections, increase it
sudo sed -i "s/^max_connections = .*/max_connections = 400/" /etc/postgresql/14/main/postgresql.conf

# Restart PostgreSQL
pg_ctlcluster 14 main restart
```

**Error:** "configuration file not found"

**Solution:**
```bash
# Create symlinks to config files
cd /var/lib/postgresql/14/main
sudo -u postgres ln -sf /etc/postgresql/14/main/postgresql.conf postgresql.conf
sudo -u postgres ln -sf /etc/postgresql/14/main/pg_hba.conf pg_hba.conf
sudo -u postgres ln -sf /etc/postgresql/14/main/pg_ident.conf pg_ident.conf

# Restart PostgreSQL
pg_ctlcluster 14 main restart
```

### Problem: Replication Lag is High

**Symptom:** Lag >60 seconds

**Diagnosis:**
```bash
# Check network connectivity
ping MASTER_SERVER_IP

# Check master server load
# (run on master server)
uptime
iostat -x 5 3

# Check if WAL receiver is running
sudo -u postgres psql -c "SELECT * FROM pg_stat_wal_receiver;"
```

**Solution:**
- High lag usually indicates network issues or master server overload
- Wait for lag to decrease as replica catches up
- If persistent, check master server performance

### Problem: SSH Key Authentication Not Working

**Symptom:** Still prompted for password

**Diagnosis:**
```bash
# Check SSH client debug output
ssh -v staging_server

# Check .ssh directory permissions (on server)
ls -ld ~/.ssh
ls -l ~/.ssh/authorized_keys

# Check sshd logs
tail -100 /var/log/auth.log | grep sshd
```

**Solution:**
```bash
# Fix permissions (on server)
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys
chown root:root ~/.ssh/authorized_keys

# Verify public key is in authorized_keys
cat ~/.ssh/authorized_keys
```

### Problem: fail2ban Banning Legitimate IPs

**Symptom:** Can't connect after failed login attempts

**Solution:**
```bash
# Unban your IP
sudo fail2ban-client set sshd unbanip YOUR_IP_ADDRESS

# Check banned IPs
sudo fail2ban-client status sshd

# Whitelist your IP (add to jail.local)
sudo nano /etc/fail2ban/jail.local
# Add under [DEFAULT]:
# ignoreip = 127.0.0.1/8 YOUR_IP_ADDRESS

# Restart fail2ban
sudo systemctl restart fail2ban
```

---

## Rollback Procedures

### Rollback SSH Configuration

```bash
# Restore original SSH config
sudo cp ~/server-config-backup/sshd_config.backup /etc/ssh/sshd_config

# Reload SSH
sudo systemctl reload sshd
```

### Rollback Firewall Rules

```bash
# View backup of original rules
cat ~/server-config-backup/ufw-rules-before.txt

# Reset UFW to defaults
sudo ufw --force reset

# Re-apply original rules manually based on backup
```

### Rollback PostgreSQL to Old Data

```bash
# Stop PostgreSQL
systemctl stop postgresql

# Remove new replica data
rm -rf /var/lib/postgresql/14/main

# Restore old backup
mv /var/lib/postgresql/14/main.backup.original /var/lib/postgresql/14/main

# Fix permissions
chown -R postgres:postgres /var/lib/postgresql/14/main

# Start PostgreSQL
systemctl start postgresql
```

### Remove Replication Slot from Master

```bash
# Connect to master server
ssh root@MASTER_SERVER_IP

# Drop replication slot
sudo -u postgres psql -c "SELECT pg_drop_replication_slot('staging_replica_slot');"

# Verify removed
sudo -u postgres psql -c "SELECT * FROM pg_replication_slots;"
```
