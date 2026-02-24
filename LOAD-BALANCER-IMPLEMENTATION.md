# Load Balancer Implementation - Server 3 (74.208.234.121)

**Project:** Dedicated Load Balancer and DNS Server Implementation
**Server:** Server 3 - 74.208.234.121
**Role:** Load Balancer + Local DNS Server
**Backend Servers:** Server 1 (217.154.252.167) and Server 2 (74.208.113.3)curl -u admin:HaproxyStats2025! http://localhost:8404 | grep -A 5 "server1-grafana" | grep -E "UP|DOWN"
curl -u admin:HaproxyStats2025! http://localhost:8404 | grep -A 5 "server2-grafana" | grep -E "UP|DOWN"
**Implementation Date:** October 2025
**Estimated Duration:** 4-5 hours

---

## Table of Contents

1. [Architecture Design](#architecture-design)
2. [Server 3 Initial Setup](#server-3-initial-setup)
3. [HAProxy Installation and Configuration](#haproxy-installation-and-configuration)
4. [Local DNS Configuration](#local-dns-configuration)
5. [SSL Certificate Setup](#ssl-certificate-setup)
6. [Prometheus Integration](#prometheus-integration)
7. [Testing and Verification](#testing-and-verification)
8. [Team Configuration](#team-configuration)

---

## Architecture Design

### New Infrastructure Layout

```
Team Members (Anywhere)
    ↓
    DNS: monitoring.local → 74.208.234.121
    ↓
Server 3 (74.208.234.121) - LOAD BALANCER
├── HAProxy (Ports 80, 443)
├── dnsmasq (Port 53)
├── HAProxy Stats (Port 8404)
└── Prometheus Exporter (Port 8405)
    ↓
    Health Checks (every 5 seconds)
    ┌──────────────┴──────────────┐
    ↓                             ↓
Server 1 (217.154.252.167)    Server 2 (74.208.113.3)
Grafana (Primary)             Grafana (Backup)
Port 3000                     Port 3000
```

### Traffic Flow

**Normal operation:**
```
User → monitoring.local → Server 3 HAProxy → Server 1 Grafana (primary)
```

**Server 1 failure:**
```
User → monitoring.local → Server 3 HAProxy → Server 2 Grafana (backup)
Failover time: 15 seconds
```

### Design Benefits

**Advantages of dedicated load balancer server:**
1. No impact on monitoring servers if load balancer needs maintenance
2. Load balancer can be restarted without affecting metrics collection
3. Clear separation of concerns
4. Easy to add more backend servers later
5. Load balancer failure doesn't affect Server 1 or Server 2 monitoring
6. Can monitor the load balancer from Server 1/2

**Network requirements:**
- Server 3 must reach Server 1 port 3000
- Server 3 must reach Server 2 port 3000
- Team members must reach Server 3 port 80/443/53
- Servers 1 and 2 must reach Server 3 for monitoring (if we monitor the LB)

---

## Server 3 Initial Setup

### Step 1: Initial Server Access and Security

#### Step 1.1: First Connection

**Connect to Server 3:**

```bash
# Initial connection (if you have password)
ssh root@74.208.234.121
```

#### Step 1.2: Apply Same Security Hardening as Server 2

**Follow the security hardening process from Server 2:**

**Quick setup:**

```bash
# On your local machine - generate new SSH key for Server 3
ssh-keygen -t ed25519 -C "server3-loadbalancer" -f ~/.ssh/server3_ed25519

# Display public key
cat ~/.ssh/server3_ed25519.pub
```

**On Server 3:**

```bash
# Add your public key
mkdir -p ~/.ssh
nano ~/.ssh/authorized_keys
# Paste public key, save

chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys

# Test key-based login from local machine before continuing
```

**Then disable password auth:**

```bash
# Edit SSH config
sudo nano /etc/ssh/sshd_config

# Add at end:
PasswordAuthentication no
PubkeyAuthentication yes
PermitRootLogin prohibit-password
UsePAM no

# Test and restart
sudo sshd -t
sudo systemctl restart sshd
```

**Set up fail2ban:**

```bash
sudo apt update
sudo apt install fail2ban -y

# Use same configuration as Server 2
sudo nano /etc/fail2ban/jail.local
```

**Use identical fail2ban config from Server 2 security hardening.**

**Set up firewall:**

```bash
# Install UFW
sudo apt install ufw -y

# Default policies
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Allow SSH first
sudo ufw allow 22/tcp comment 'SSH'

# Allow load balancer ports
sudo ufw allow 80/tcp comment 'HAProxy HTTP'
sudo ufw allow 443/tcp comment 'HAProxy HTTPS'
sudo ufw allow 53/udp comment 'DNS queries'
sudo ufw allow 53/tcp comment 'DNS queries TCP'

# Allow HAProxy stats from Server 1 and 2 only
sudo ufw allow from 217.154.252.167 to any port 8404 comment 'HAProxy stats from Server 1'
sudo ufw allow from 74.208.113.3 to any port 8404 comment 'HAProxy stats from Server 2'

# Allow Prometheus to scrape HAProxy metrics
sudo ufw allow from 217.154.252.167 to any port 8405 comment 'HAProxy metrics from Server 1'
sudo ufw allow from 74.208.113.3 to any port 8405 comment 'HAProxy metrics from Server 2'

# Enable firewall
sudo ufw enable
```

**Create SSH config on your local machine:**

```powershell
# Edit SSH config
notepad $env:USERPROFILE\.ssh\config

# Add:
Host loadbalancer
    HostName 74.208.234.121
    User root
    IdentityFile ~/.ssh/server3_ed25519
    IdentitiesOnly yes
```

**Now you can access with:**
```bash
ssh loadbalancer
```

---

### Step 2: System Preparation

#### Step 2.1: Update System

```bash
ssh loadbalancer

# Update packages
sudo apt update
sudo apt upgrade -y

# Install required utilities
sudo apt install curl wget net-tools dnsutils -y

# Verify system
uname -a
free -h
df -h
```

#### Step 2.2: Verify Network Connectivity

```bash
# Test can reach Server 1 Grafana
curl -I http://217.154.252.167:3000

# Test can reach Server 2 Grafana
curl -I http://74.208.113.3:3000

# Both should return HTTP 200 or 302
```

**If either fails:**
- Check firewall on backend servers
- Verify Grafana is running
- Check network routing

#### Step 2.3: Open Firewall on Backend Servers

**On Server 1:**
```bash
ssh root@217.154.252.167

# Allow Server 3 to access Grafana
sudo ufw allow from 74.208.234.121 to any port 3000 proto tcp comment 'Load Balancer health checks'
```

**On Server 2:**
```bash
ssh analysis_server

# Allow Server 3 to access Grafana
sudo ufw allow from 74.208.234.121 to any port 3000 proto tcp comment 'Load Balancer health checks'
```

---

## HAProxy Installation and Configuration

### Step 3.1: Install HAProxy

```bash
ssh loadbalancer

# Install HAProxy
sudo apt install haproxy -y

# Verify installation
haproxy -v
```

Expected: HAProxy version 2.4+ or higher

### Step 3.2: Create HAProxy Configuration

```bash
# Backup default configuration
sudo cp /etc/haproxy/haproxy.cfg /etc/haproxy/haproxy.cfg.original

# Create new configuration
sudo nano /etc/haproxy/haproxy.cfg
```

**Complete HAProxy configuration for Server 3:**

```haproxy
#---------------------------------------------------------------------
# Global settings
#---------------------------------------------------------------------
global
    log /dev/log local0
    log /dev/log local1 notice
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin expose-fd listeners
    stats timeout 30s
    user haproxy
    group haproxy
    daemon

    # Default SSL material locations
    ca-base /etc/ssl/certs
    crt-base /etc/ssl/private

    # SSL configuration
    ssl-default-bind-ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256
    ssl-default-bind-options ssl-min-ver TLSv1.2 no-tls-tickets

    # Performance tuning
    maxconn 4096
    tune.ssl.default-dh-param 2048

#---------------------------------------------------------------------
# Defaults
#---------------------------------------------------------------------
defaults
    log     global
    mode    http
    option  httplog
    option  dontlognull
    option  http-server-close
    option  forwardfor except 127.0.0.0/8
    option  redispatch
    retries 3
    timeout connect 5s
    timeout client  50s
    timeout server  50s
    timeout http-keep-alive 5s
    timeout check 5s

    # Error pages
    errorfile 400 /etc/haproxy/errors/400.http
    errorfile 403 /etc/haproxy/errors/403.http
    errorfile 408 /etc/haproxy/errors/408.http
    errorfile 500 /etc/haproxy/errors/500.http
    errorfile 502 /etc/haproxy/errors/502.http
    errorfile 503 /etc/haproxy/errors/503.http
    errorfile 504 /etc/haproxy/errors/504.http

#---------------------------------------------------------------------
# HAProxy Statistics Dashboard
#---------------------------------------------------------------------
frontend stats
    bind *:8404
    mode http
    stats enable
    stats uri /
    stats refresh 5s
    stats show-legends
    stats show-node
    stats admin if TRUE

    # Basic authentication for stats
    stats auth admin:CHANGE_THIS_PASSWORD

    # Prometheus metrics endpoint
    http-request use-service prometheus-exporter if { path /metrics }

#---------------------------------------------------------------------
# Main HTTP Frontend (Port 80)
#---------------------------------------------------------------------
frontend http_frontend
    bind *:80
    mode http

    # Logging
    option httplog
    log global

    # Capture headers for monitoring
    capture request header Host len 50
    capture request header User-Agent len 100

    # Security headers
    http-response set-header X-Frame-Options SAMEORIGIN
    http-response set-header X-Content-Type-Options nosniff
    http-response set-header X-XSS-Protection "1; mode=block"

    # Load balancer health check endpoint
    acl is_health_check path /lb-health
    monitor-uri /lb-health

    # Route to Grafana backend
    default_backend grafana_cluster

#---------------------------------------------------------------------
# Grafana Backend Cluster
#---------------------------------------------------------------------
backend grafana_cluster
    mode http
    balance roundrobin

    # Health check configuration
    option httpchk GET /api/health
    http-check expect status 200

    # Server timeout settings
    timeout server 60s
    timeout connect 10s

    # Session persistence (sticky sessions based on source IP)
    stick-table type ip size 1m expire 30m
    stick on src

    # Backend server definitions
    # Primary: Server 1 Grafana
    server server1-grafana 217.154.252.167:3000 check inter 5s fall 3 rise 2 weight 100

    # Backup: Server 2 Grafana (only used if Server 1 fails)
    server server2-grafana 74.208.113.3:3000 check inter 5s fall 3 rise 2 weight 100 backup

    # Request forwarding headers
    http-request set-header X-Forwarded-Host %[req.hdr(Host)]
    http-request set-header X-Forwarded-For %[src]
    http-request set-header X-Forwarded-Proto http

    # Response header manipulation
    http-response set-header X-Served-By %s
```

**Configuration parameters explained:**

**Health check settings:**
- `inter 5s`: Check every 5 seconds
- `fall 3`: Mark as down after 3 consecutive failures (15 seconds)
- `rise 2`: Mark as up after 2 consecutive successes (10 seconds)
- `weight 100`: Equal weight for load distribution

**Backend designation:**
- `server1-grafana`: Primary server (gets all traffic when healthy)
- `server2-grafana backup`: Backup server (only receives traffic when primary fails)

**Sticky sessions:**
- `stick on src`: Same source IP always goes to same backend
- Purpose: Maintains user session consistency
- Duration: 30 minutes of inactivity

### Step 3.3: Validate and Start HAProxy

```bash
# Test configuration syntax
sudo haproxy -c -f /etc/haproxy/haproxy.cfg
```

**Expected:** "Configuration file is valid"

**If errors appear:** Fix syntax before proceeding

```bash
# Enable HAProxy service
sudo systemctl enable haproxy

# Start HAProxy
sudo systemctl start haproxy

# Verify service is running
sudo systemctl status haproxy
```

**Expected:** "active (running)" in green

### Step 3.4: Verify HAProxy is Working

```bash
# Check HAProxy is listening on ports
sudo ss -tlnp | grep haproxy

# Expected:
# Port 80 - HTTP frontend
# Port 8404 - Statistics dashboard
```

**Test basic connectivity:**

```bash
# Test HTTP endpoint
curl -I http://localhost:80

# Should return Grafana response or redirect
```

**Access statistics dashboard:**

```bash
# Test stats page
curl -u admin:CHANGE_THIS_PASSWORD http://localhost:8404
```

**Or in browser:** http://74.208.234.121:8404

Expected: HAProxy statistics page showing both backend servers

---

## Local DNS Configuration

### Step 4.1: Install dnsmasq

```bash
ssh loadbalancer

# Install dnsmasq
sudo apt install dnsmasq -y

# Stop service (will configure first)
sudo systemctl stop dnsmasq
```

### Step 4.2: Configure dnsmasq for Local DNS

```bash
# Backup default configuration
sudo cp /etc/dnsmasq.conf /etc/dnsmasq.conf.original

# Create custom monitoring DNS configuration
sudo nano /etc/dnsmasq.d/monitoring.conf
```

**dnsmasq configuration:**

```conf
# Monitoring Infrastructure DNS Configuration
# Server 3 (74.208.234.121) - Load Balancer and DNS

# Local domain definition
domain=fandom.local
local=/fandom.local/
expand-hosts

# Listen on Server 3's IP and localhost
listen-address=127.0.0.1,74.208.234.121
bind-interfaces

# Upstream DNS servers (for internet domains)
server=8.8.8.8
server=8.8.4.4
server=1.1.1.1

# Do not read /etc/hosts (we define everything here)
no-hosts

# Local DNS entries for monitoring infrastructure
# Load balancer (Server 3)
address=/monitoring.fandom.local/74.208.234.121
address=/grafana.fandom.local/74.208.234.121
address=/lb.fandom.local/74.208.234.121

# Direct server access (if needed)
address=/server1.fandom.local/217.154.252.167
address=/server2.fandom.local/74.208.113.3
address=/server3.fandom.local/74.208.234.121

# Alternative short names
address=/monitoring.local/74.208.234.121
address=/grafana.local/74.208.234.121

# PTR records (reverse DNS) - optional
ptr-record=121.234.208.74.in-addr.arpa,server3.fandom.local
ptr-record=167.252.154.217.in-addr.arpa,server1.fandom.local
ptr-record=3.113.208.74.in-addr.arpa,server2.fandom.local

# Cache configuration
cache-size=2000
neg-ttl=60
local-ttl=300

# Logging
log-queries
log-facility=/var/log/dnsmasq.log

# DHCP disabled (DNS only)
no-dhcp-interface=*

# Performance
dns-forward-max=150
```

**Configuration summary:**

**Primary access points:**
- `monitoring.fandom.local` → 74.208.234.121 (Load Balancer)
- `grafana.fandom.local` → 74.208.234.121 (Load Balancer)
- `monitoring.local` → 74.208.234.121 (Short name alternative)

**Direct server access (bypass load balancer):**
- `server1.fandom.local` → 217.154.252.167
- `server2.fandom.local` → 74.208.113.3
- `server3.fandom.local` → 74.208.234.121

### Step 4.3: Start and Enable dnsmasq

```bash
# Start dnsmasq
sudo systemctl start dnsmasq

# Enable on boot
sudo systemctl enable dnsmasq

# Verify status
sudo systemctl status dnsmasq
```

Expected: "active (running)"

### Step 4.4: Test DNS Resolution

```bash
# Test from Server 3 itself
nslookup monitoring.local 127.0.0.1

# Expected output:
# Server: 127.0.0.1
# Address: 127.0.0.1#53
# Name: monitoring.local
# Address: 74.208.234.121

# Test with dig for more details
dig @127.0.0.1 monitoring.fandom.local

# Test reverse DNS
dig @127.0.0.1 -x 74.208.234.121
```

**All tests should return 74.208.234.121**

### Step 4.5: Test DNS from Backend Servers

```bash
# From Server 1
ssh root@217.154.252.167
nslookup monitoring.local 74.208.234.121

# From Server 2
ssh analysis_server
nslookup monitoring.local 74.208.234.121
```

Both should resolve to 74.208.234.121

---

## SSL Certificate Setup

### Step 5.1: Generate Self-Signed Certificate

```bash
ssh loadbalancer

# Create certificate directory
sudo mkdir -p /etc/haproxy/certs

# Generate self-signed certificate (10-year validity)
sudo openssl req -x509 -nodes -days 3650 -newkey rsa:4096 \
  -keyout /etc/haproxy/certs/monitoring.key \
  -out /etc/haproxy/certs/monitoring.crt \
  -subj "/C=US/ST=State/L=City/O=Fandom/OU=Monitoring/CN=monitoring.fandom.local" \
  -addext "subjectAltName=DNS:monitoring.fandom.local,DNS:monitoring.local,DNS:grafana.fandom.local,DNS:grafana.local,IP:74.208.234.121"

# Combine certificate and key for HAProxy
sudo cat /etc/haproxy/certs/monitoring.crt /etc/haproxy/certs/monitoring.key \
  > /etc/haproxy/certs/monitoring.pem

# Set secure permissions
sudo chmod 600 /etc/haproxy/certs/monitoring.pem
sudo chown haproxy:haproxy /etc/haproxy/certs/monitoring.pem

# Verify certificate
openssl x509 -in /etc/haproxy/certs/monitoring.crt -noout -text | grep -A 2 "Subject:"
```

### Step 5.2: Update HAProxy for HTTPS

```bash
sudo nano /etc/haproxy/haproxy.cfg
```

**Modify the http_frontend section:**

```haproxy
#---------------------------------------------------------------------
# Main Frontend (HTTP and HTTPS)
#---------------------------------------------------------------------
frontend http_frontend
    bind *:80
    bind *:443 ssl crt /etc/haproxy/certs/monitoring.pem
    mode http

    # Redirect HTTP to HTTPS
    redirect scheme https code 301 if !{ ssl_fc }

    # HTTPS security headers
    http-response set-header Strict-Transport-Security "max-age=31536000; includeSubDomains" if { ssl_fc }
    http-response set-header X-Frame-Options SAMEORIGIN
    http-response set-header X-Content-Type-Options nosniff
    http-response set-header X-XSS-Protection "1; mode=block"

    # Load balancer health check
    monitor-uri /lb-health

    # Route to backend
    default_backend grafana_cluster
```

**Restart HAProxy:**

```bash
sudo systemctl restart haproxy

# Check for errors
sudo systemctl status haproxy

# View logs if issues
sudo journalctl -u haproxy -n 50
```

### Step 5.3: Test HTTPS

```bash
# Test HTTPS connection (ignore cert warning with -k)
curl -k -I https://74.208.234.121

# Should return Grafana response

# Test HTTP redirect
curl -I http://74.208.234.121

# Should return HTTP 301 redirect to HTTPS
```

---

## Prometheus Integration

### Step 6.1: Configure HAProxy Metrics Export

HAProxy 2.x has built-in Prometheus exporter. Already configured in stats frontend with `/metrics` endpoint.

**Test metrics endpoint:**

```bash
ssh loadbalancer

curl http://localhost:8404/metrics | grep haproxy_backend_up
```

Expected: Metrics showing backend server status

### Step 6.2: Add HAProxy to Server 1 Prometheus

**On Server 1:**

```bash
ssh root@217.154.252.167
cd ~/Monitoring-System

# Edit Prometheus configuration
nano config/prometheus/prometheus.yml
```

**Add new scrape job:**

```yaml
  # HAProxy Load Balancer Monitoring
  - job_name: 'haproxy'
    basic_auth:
      username: admin
      password: HAPROXY_STATS_PASSWORD
    static_configs:
      - targets: ['74.208.234.121:8404']
        labels:
          instance: 'loadbalancer'
          server: 'server3'
    metrics_path: /metrics
    scrape_interval: 15s
```

**Reload Prometheus:**

```bash
docker-compose restart prometheus

# Wait for startup
sleep 10

# Verify HAProxy target is up
curl http://localhost:9090/api/v1/targets | grep haproxy
```

### Step 6.3: Create Load Balancer Monitoring Dashboard

**Dashboard panels needed:**

1. **Backend Server Health**
   - Query: `haproxy_backend_up{backend="grafana_cluster"}`
   - Visualization: Stat panel with color thresholds
   - Green = 1 (UP), Red = 0 (DOWN)

2. **Active Backend Server**
   - Query: `haproxy_server_status{backend="grafana_cluster"}`
   - Shows which server is currently handling traffic

3. **Requests Per Second**
   - Query: `rate(haproxy_backend_http_responses_total{backend="grafana_cluster"}[5m])`
   - Shows traffic load through load balancer

4. **Response Time**
   - Query: `haproxy_backend_response_time_average_seconds{backend="grafana_cluster"}`
   - Monitors backend performance

5. **Session Count**
   - Query: `haproxy_backend_current_sessions{backend="grafana_cluster"}`
   - Shows active user connections

6. **Health Check History**
   - Query: `haproxy_backend_check_up_down_total{backend="grafana_cluster"}`
   - Track failover events

**Dashboard JSON will be created separately**

### Step 6.4: Create Load Balancer Alerts

```bash
# On Server 1
cd ~/Monitoring-System
nano config/prometheus/alerts.yml
```

**Add alert rules:**

```yaml
  - name: load_balancer_health
    interval: 30s
    rules:
      # CRITICAL: Load balancer unreachable
      - alert: LoadBalancerDown
        expr: up{job="haproxy"} == 0
        for: 2m
        labels:
          severity: critical
          service: load_balancer
        annotations:
          summary: "Load balancer (Server 3) is unreachable"
          description: "HAProxy on Server 3 is not responding to health checks."

      # CRITICAL: All Grafana backends down
      - alert: AllGrafanaBackendsDown
        expr: sum(haproxy_backend_up{backend="grafana_cluster"}) == 0
        for: 1m
        labels:
          severity: critical
          service: monitoring
        annotations:
          summary: "All Grafana instances are down"
          description: "Both Server 1 and Server 2 Grafana are unavailable. Monitoring is offline."

      # WARNING: Primary Grafana down (failover active)
      - alert: PrimaryGrafanaDown
        expr: haproxy_server_up{backend="grafana_cluster",server="server1-grafana"} == 0
        for: 2m
        labels:
          severity: warning
          service: monitoring
        annotations:
          summary: "Primary Grafana (Server 1) is down - running on backup"
          description: "Server 1 Grafana is down. Traffic automatically routed to Server 2."

      # INFO: Failover occurred
      - alert: GrafanaFailoverOccurred
        expr: changes(haproxy_backend_active_servers{backend="grafana_cluster"}[5m]) > 0
        for: 1m
        labels:
          severity: info
          service: monitoring
        annotations:
          summary: "Grafana failover event detected"
          description: "Active backend server changed. Check HAProxy stats for details."
```

**Reload Prometheus:**

```bash
docker-compose restart prometheus
```

---

## Testing and Verification

### Test 7.1: Basic Load Balancer Functionality

**Test HTTP access:**

```bash
# From any server or your local machine
curl -I http://74.208.234.121

# Expected: HTTP 301 (redirect to HTTPS)

# Test HTTPS
curl -k -I https://74.208.234.121

# Expected: HTTP 200 or 302 (Grafana login redirect)
```

### Test 7.2: DNS Resolution Testing

**Test from external machine:**

```powershell
# On your local Windows machine (after configuring DNS)
nslookup monitoring.local 74.208.234.121

# Expected:
# Server: 74.208.234.121
# Name: monitoring.local
# Address: 74.208.234.121
```

**Test full access flow:**

```powershell
# Should resolve and connect
ping monitoring.local

# Access in browser
# Navigate to: http://monitoring.local
# Should redirect to HTTPS and show Grafana
```

### Test 7.3: Failover Testing (Critical)

**Test automatic failover:**

**Scenario 1: Stop Server 1 Grafana**

```bash
# On Server 1
ssh root@217.154.252.167
cd ~/Monitoring-System
docker-compose stop grafana

# Wait 15 seconds for health checks to fail

# Check HAProxy stats
curl -u admin:PASSWORD http://74.208.234.121:8404 | grep "server1-grafana\|server2-grafana"

# server1-grafana should show DOWN
# server2-grafana should show UP and ACTIVE

# Test access still works
curl -k https://monitoring.local

# Should connect successfully to Server 2

# Restart Server 1 Grafana
docker-compose start grafana

# Wait 10 seconds

# Traffic should automatically return to Server 1
```

**Expected downtime:** 15-20 seconds during failover

**Scenario 2: Stop Server 2 Grafana**

```bash
# On Server 2
ssh analysis_server
cd ~/Monitoring-System
docker-compose stop grafana

# HAProxy should show:
# server2-grafana: DOWN (expected - it's backup)
# server1-grafana: UP (still serving traffic)

# No impact on users (Server 2 is backup)

# Restart
docker-compose start grafana
```

**Expected impact:** None (backup server)

### Test 7.4: Load Distribution Test

**Generate test traffic:**

```bash
# Make 20 requests through load balancer
for i in {1..20}; do
  curl -k -s -o /dev/null https://monitoring.local
  echo "Request $i sent"
  sleep 1
done

# Check HAProxy stats for request distribution
curl -u admin:PASSWORD http://74.208.234.121:8404 | grep -A 5 "grafana_cluster"
```

**Expected:** All requests go to server1-grafana (primary) when healthy

### Test 7.5: Monitoring Integration Test

**Verify HAProxy metrics in Prometheus:**

```bash
# On Server 1
curl 'http://localhost:9090/api/v1/query?query=haproxy_backend_up' | jq

# Should show metric data for grafana_cluster backend
```

**Verify alerts are loaded:**

```bash
curl http://localhost:9090/api/v1/alerts | grep LoadBalancer
```

**Check Grafana can query load balancer metrics:**

1. Open Server 1 Grafana: http://217.154.252.167:3000
2. Go to Explore
3. Run query: `haproxy_backend_up{backend="grafana_cluster"}`
4. Should return value: 2 (both backends up)

---

## Team Configuration

### Team Member DNS Setup

**Provide these instructions to all team members:**

#### For Windows Users

**Option A: Automatic DNS (Recommended)**

```
1. Open Settings > Network & Internet > Network Connections
2. Right-click your active network adapter > Properties
3. Select "Internet Protocol Version 4 (TCP/IPv4)"
4. Click Properties
5. Select "Use the following DNS server addresses:"
   - Preferred DNS server: 74.208.234.121
   - Alternate DNS server: 8.8.8.8
6. Click OK
7. Open Command Prompt and run: ipconfig /flushdns
8. Test: ping monitoring.local
```

**Option B: Hosts File (Simpler but no DNS features)**

```powershell
# Edit hosts file as Administrator
notepad C:\Windows\System32\drivers\etc\hosts

# Add line:
74.208.234.121  monitoring.local grafana.local monitoring.fandom.local
```

#### For Linux/Mac Users

**Edit resolv.conf:**

```bash
# Temporary method
sudo nano /etc/resolv.conf

# Add as first line:
nameserver 74.208.234.121
nameserver 8.8.8.8
```

**Or for permanent (Ubuntu/systemd):**

```bash
sudo nano /etc/systemd/resolved.conf

# Add under [Resolve]:
[Resolve]
DNS=74.208.234.121 8.8.8.8
Domains=~fandom.local ~local

sudo systemctl restart systemd-resolved
```

#### Team Verification

**Each team member should test:**

```bash
# Test DNS resolution
ping monitoring.local

# Should resolve to 74.208.234.121 and respond

# Test access in browser
# Navigate to: http://monitoring.local
# Should redirect to HTTPS
# Accept certificate warning (one-time)
# Login to Grafana
```

### Team Access Guide

**Primary access point:** https://monitoring.local

**Alternative access methods:**
- Direct Server 1: http://217.154.252.167:3000
- Direct Server 2: http://74.208.113.3:3000
- Load balancer IP: https://74.208.234.121

**Credentials:**
- Same Grafana credentials as before
- No changes to authentication

**SSL Certificate:**
- Browser will show warning (self-signed certificate)
- Team can install certificate to remove warning
- Or click "Advanced" > "Proceed to monitoring.local"

---

## Post-Implementation Configuration

### Update Grafana Root URL

**For proper redirects and embedding, update Grafana configuration on both servers:**

**On Server 1:**

```bash
cd ~/Monitoring-System
nano .env
```

**Add/update:**
```bash
GF_SERVER_ROOT_URL=https://monitoring.local
GF_SERVER_DOMAIN=monitoring.local
```

**Restart Grafana:**
```bash
docker-compose restart grafana
```

**Repeat on Server 2**

### Update Documentation

**Update team documentation to reflect new access:**

- Main access point: https://monitoring.local (through load balancer)
- Fallback: Direct server access if load balancer down
- DNS server: 74.208.234.121 (configure in network settings)

---

## Monitoring the Load Balancer

### HAProxy Statistics Dashboard Access

**URL:** http://74.208.234.121:8404
**Credentials:** admin / [password set in haproxy.cfg]

**Information available:**
- Real-time request rate
- Backend server status (UP/DOWN)
- Session statistics
- Response time metrics
- Queue statistics
- Error rates

### Prometheus Metrics Available

```promql
# Backend server health (1=up, 0=down)
haproxy_backend_up{backend="grafana_cluster",server="server1-grafana"}
haproxy_backend_up{backend="grafana_cluster",server="server2-grafana"}

# Active backend servers
haproxy_backend_active_servers{backend="grafana_cluster"}

# Total requests
rate(haproxy_backend_http_responses_total{backend="grafana_cluster"}[5m])

# Request errors
rate(haproxy_backend_http_responses_total{backend="grafana_cluster",code="5xx"}[5m])

# Current sessions
haproxy_backend_current_sessions{backend="grafana_cluster"}

# Response time
haproxy_backend_response_time_average_seconds{backend="grafana_cluster"}
```

---

## Rollback Procedures

### Complete Rollback

If load balancer causes issues:

```bash
# On Server 3
sudo systemctl stop haproxy
sudo systemctl stop dnsmasq
sudo systemctl disable haproxy
sudo systemctl disable dnsmasq

# Team reverts to direct access
# Server 1: http://217.154.252.167:3000
# Server 2: http://74.208.113.3:3000

# No data loss, monitoring continues on individual servers
```

### Partial Rollback

**Disable HTTPS, keep HTTP load balancing:**

```bash
sudo nano /etc/haproxy/haproxy.cfg

# Remove or comment out:
# bind *:443 ssl crt /etc/haproxy/certs/monitoring.pem
# redirect scheme https code 301 if !{ ssl_fc }

sudo systemctl restart haproxy
```

---

## Expected Outcomes

### Functional Outcomes

**Team access:**
- Single URL for all monitoring: https://monitoring.local
- Automatic failover if primary server fails
- Transparent to end users (no manual switching)
- Encrypted traffic (HTTPS)

**Operational benefits:**
- Visibility into load balancer health via Grafana
- Automated alerts on backend failures
- Request distribution metrics
- Simplified team onboarding (one URL to remember)

### Performance Outcomes

**Response time:**
- Additional latency: 5-10ms (HAProxy processing)
- Negligible impact on user experience

**Reliability:**
- Automatic failover: 15 seconds
- Manual failover (current): 2-5 minutes
- Improvement: 8-20x faster recovery

**Availability:**
- Current: 99% (manual intervention required)
- With load balancer: 99.9% (automatic failover)
- Improvement: 10x reduction in downtime

---

## Next Steps

### Immediate (Week 1)

1. Review and approve this implementation plan
2. Schedule maintenance window (low-usage period)
3. Notify team of upcoming changes
4. Implement security hardening on Server 3
5. Deploy HAProxy and dnsmasq
6. Test thoroughly before team rollout

### Short-term (Month 1)

7. Create load balancer monitoring dashboard
8. Configure team member DNS settings
9. Distribute SSL certificate
10. Monitor for one week
11. Collect team feedback
12. Tune configuration as needed

### Long-term (Quarter 1)

13. Consider domain name purchase for proper SSL
14. Implement additional backend servers as infrastructure grows
15. Evaluate advanced load balancing algorithms
16. Consider geographic distribution if needed

---

## Resource Requirements Summary

**Server 3 specifications needed:**
- RAM: 2GB minimum (1GB for OS, 512MB for HAProxy/dnsmasq, 512MB headroom)
- CPU: 2 cores minimum
- Disk: 20GB minimum (OS + logs)
- Network: 100Mbps minimum
- OS: Ubuntu Server 20.04 or higher

**Estimated resource usage:**
- HAProxy: 50-100MB RAM, 2-5% CPU
- dnsmasq: 10-20MB RAM, <1% CPU
- Total: ~150MB RAM, <10% CPU under normal load

**Network bandwidth:**
- Health checks: ~20KB/minute
- DNS queries: ~5KB/hour
- Proxied traffic: Depends on team usage (estimated <1Mbps)

---

## Success Metrics

**Technical metrics:**
- Load balancer uptime: >99.9%
- Failover time: <20 seconds
- Health check success rate: >99%
- DNS query response time: <10ms

**Operational metrics:**
- Team adoption rate: 100% within 2 weeks
- Reduction in "service unavailable" incidents: >90%
- Mean time to recovery improvement: 8x faster

**User satisfaction:**
- Single URL for access (simplified)
- Faster failover (improved reliability)
- HTTPS encryption (improved security)

---

**Implementation plan complete and ready for execution.**

**Approval status:** Pending review
**Questions or modifications:** Contact infrastructure team

END OF DOCUMENT
