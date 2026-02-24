# 🛡️ Monitoring System Reliability & High Availability Architecture

## Executive Summary

This document outlines the High Availability (HA) architecture for the PostgreSQL Monitoring Stack, ensuring monitoring remains operational even during server failures.

---

## 🎯 Reliability Goals

| Metric | Target | Current |
|--------|--------|---------|
| **Grafana Availability** | 99.9% (8.7 hours downtime/year) | 99% (manual failover) |
| **Monitoring Data Loss** | 0% during failures | 0% (30-day retention) |
| **Failover Time** | < 2 minutes | Manual (5-10 minutes) |
| **Recovery Time Objective (RTO)** | < 5 minutes | ~15 minutes |
| **Recovery Point Objective (RPO)** | 0 data loss | 0 data loss |

---

## 🏗️ Current Architecture (Single Point of Failure)

```
Server 1 (217.154.252.167) - PRIMARY MONITORING HUB
├── Grafana (Port 3000) ← SPOF if this fails
├── Prometheus (Port 9090) ← Stores all metrics
├── postgres_exporter
├── cadvisor
├── loki
└── promtail

Server 2 (74.208.113.3) - MONITORED SERVER
├── Prometheus (local metrics)
├── node_exporter
├── cadvisor
└── Exporters
```

**Problem:** If Server 1 fails, you lose Grafana access (monitoring blind)

---

## ✅ Recommended HA Architecture

### **Tier 1: Basic Reliability (CURRENT - Good for 2 servers)**

```
Server 1 (Primary Monitoring):
├── Grafana ← Main access point
├── Prometheus ← Scrapes all servers
    ├── Server 1 metrics (local)
    ├── Server 2 metrics (remote)
    └── Future servers...

Server 2 (Backup Monitoring):
├── Grafana ← Backup access (manually configured)
├── Prometheus ← Local metrics
    └── Can add Server 1 as datasource

Failover: Manual
- If Server 1 down → Access Server 2 Grafana (http://74.208.113.3:3000)
- Takes 30 seconds (just switch URL)
```

**Pros:**
- ✅ Simple (already have this)
- ✅ No additional infrastructure
- ✅ Works for small deployments

**Cons:**
- ⚠️ Manual failover
- ⚠️ Dashboards not synced automatically

---

### **Tier 2: Semi-Automated HA (RECOMMENDED for 2-5 servers)**

```
                    nginx Load Balancer
                  (monitoring.company.com)
                           ↓
                    Health Checks
                    ┌──────┴──────┐
                    ↓             ↓
            Server 1 Grafana  Server 2 Grafana
                    ↓             ↓
            Shared PostgreSQL Database
            (dashboards, users, settings)
                    ↓
            Both scrape all servers

Prometheus on Each Server:
├── Server 1 Prometheus (primary)
├── Server 2 Prometheus (backup)
└── Data synchronized via federation
```

**Features:**
- ✅ Automatic failover (5-10 seconds)
- ✅ Both Grafanas always in sync
- ✅ Single URL for access
- ✅ Users/dashboards shared

**Implementation Time:** 2-3 hours

---

### **Tier 3: Enterprise HA (For 5+ servers)**

```
Load Balancer (HAProxy/nginx)
    ↓
┌───┴────┬────────┬────────┐
↓        ↓        ↓        ↓
Grafana  Grafana  Grafana  Grafana
(3+ instances across servers)
    ↓
Shared Database (PostgreSQL with replication)
    ├── Primary
    └── Replica (automatic failover)

Prometheus Federation:
├── Global Prometheus (aggregates all)
├── Regional Prometheus (per datacenter)
└── Local Prometheus (per server)
```

**For large deployments (10+ servers)**

---

## 🔧 Implementation Guide

### **Phase 1: Current State Enhancement (30 minutes)**

**What to do:**

1. **Configure Server 2 Grafana as backup:**
   - Add Server 1 Prometheus as datasource in Server 2 Grafana
   - Import all dashboards to Server 2
   - Document backup URL

2. **Create health check script:**
   ```bash
   #!/bin/bash
   # Check if Server 1 Grafana is accessible
   if ! curl -f http://217.154.252.167:3000/api/health; then
     echo "ALERT: Server 1 Grafana is down! Use backup: http://74.208.113.3:3000"
     # Send alert
   fi
   ```

3. **Document failover procedure:**
   - Save both URLs in team wiki
   - Create runbook for switching

**Result:** Manual failover ready in 30 seconds

---

### **Phase 2: Shared Database Setup (2-3 hours)**

**Requirements:**
- PostgreSQL database (can use your existing DB server)
- Network access from both servers to database

**Implementation:**

**Step 1: Create Grafana database on PostgreSQL server:**

```sql
CREATE DATABASE grafana_shared;
CREATE USER grafana WITH PASSWORD 'SecureGrafanaPass123!';
GRANT ALL PRIVILEGES ON DATABASE grafana_shared TO grafana;
```

**Step 2: Update docker-compose.yml on BOTH servers:**

```yaml
grafana:
  environment:
    # ... existing settings ...
    - GF_DATABASE_TYPE=postgres
    - GF_DATABASE_HOST=217.154.252.167:6432
    - GF_DATABASE_NAME=grafana_shared
    - GF_DATABASE_USER=grafana
    - GF_DATABASE_PASSWORD=SecureGrafanaPass123!
    - GF_DATABASE_SSL_MODE=disable
```

**Step 3: Restart both Grafanas:**

```bash
docker-compose restart grafana
```

**Result:** Both Grafanas share same dashboards, users, settings!

---

### **Phase 3: Load Balancer Setup (1-2 hours)**

**Option A: nginx on Server 1 (Simple)**

**Install nginx on Server 1:**

```nginx
# /etc/nginx/sites-available/grafana
upstream grafana_backend {
    server 217.154.252.167:3000 max_fails=3 fail_timeout=30s;
    server 74.208.113.3:3000 backup;  # Used if primary fails
}

server {
    listen 80;
    server_name monitoring.yourcompany.com;

    location / {
        proxy_pass http://grafana_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    # Health check
    location /api/health {
        proxy_pass http://grafana_backend/api/health;
    }
}
```

**Option B: HAProxy (More Features)**

```haproxy
frontend grafana_frontend
    bind *:80
    default_backend grafana_servers

backend grafana_servers
    balance roundrobin
    option httpchk GET /api/health
    http-check expect status 200

    server grafana1 217.154.252.167:3000 check inter 5s fall 3 rise 2
    server grafana2 74.208.113.3:3000 check inter 5s fall 3 rise 2 backup
```

**Option C: DNS Round Robin (No extra infrastructure)**

```
monitoring.yourcompany.com
    A record: 217.154.252.167
    A record: 74.208.113.3
    TTL: 60 seconds
```

Browser tries both automatically if one fails.

---

## 📊 Prometheus Data Replication Strategy

### **Option 1: Prometheus Federation (Recommended)**

**Server 1 Prometheus becomes "Global" - scrapes from Server 2 Prometheus:**

```yaml
# Server 1 prometheus.yml
scrape_configs:
  # Federate from Server 2
  - job_name: 'federate-server2'
    scrape_interval: 30s
    honor_labels: true
    metrics_path: '/federate'
    params:
      'match[]':
        - '{job="node"}'
        - '{job="cadvisor"}'
    static_configs:
      - targets:
        - '74.208.113.3:9090'
```

**Benefits:**
- ✅ Server 1 has ALL metrics (from all servers)
- ✅ Even if Server 2 Prometheus fails, Server 1 has the data
- ✅ Long-term historical data centralized

---

### **Option 2: Prometheus Remote Write (Advanced)**

Both Prometheus instances write to central storage:

```yaml
# Both Server 1 and Server 2 prometheus.yml
remote_write:
  - url: "http://central-storage:9009/api/v1/push"
    queue_config:
      max_samples_per_send: 10000
```

**Requires:** VictoriaMetrics, Thanos, or Cortex

---

## 🔄 Automated Backup Strategy

### **Dashboard Backup (Daily)**

```bash
#!/bin/bash
# /root/backup-grafana-dashboards.sh

# Export all dashboards from Grafana
for dash_uid in $(curl -s http://admin:SecurePass2024!@localhost:3000/api/search | jq -r '.[].uid'); do
    curl -s http://admin:SecurePass2024!@localhost:3000/api/dashboards/uid/$dash_uid | jq . > /backup/dashboards/${dash_uid}.json
done

# Sync to both servers and git
rsync -av /backup/dashboards/ user@74.208.113.3:/backup/dashboards/
cd /root/Monitoring-System && git add dashboards/ && git commit -m "Auto backup" && git push
```

**Run daily via cron:**
```cron
0 2 * * * /root/backup-grafana-dashboards.sh
```

---

### **Prometheus Data Backup (Weekly)**

```bash
#!/bin/bash
# Create Prometheus snapshot
curl -XPOST http://localhost:9090/api/v1/admin/tsdb/snapshot

# Copy snapshot to backup location
SNAPSHOT=$(ls -t /prometheus/snapshots/ | head -1)
tar -czf /backup/prometheus-${DATE}.tar.gz /prometheus/snapshots/${SNAPSHOT}

# Upload to S3 or backup server
```

---

## 🚨 Failover Scenarios & Recovery

### **Scenario 1: Server 1 Grafana Fails**

**Detection:**
- Health check fails
- Users can't access http://217.154.252.167:3000

**Automatic Response:**
- Load balancer redirects to Server 2 Grafana
- Users automatically see backup Grafana

**Manual Response (if no load balancer):**
- Team switches to: http://74.208.113.3:3000
- All dashboards available (if shared DB configured)

**Recovery:**
- Fix Server 1
- Restart Grafana
- Load balancer automatically adds it back

**Downtime:** 0-30 seconds (with LB) or manual switch

---

### **Scenario 2: Server 1 Prometheus Fails**

**Detection:**
- Metrics stop updating
- Grafana panels show stale data

**Response:**
- Server 2 Prometheus continues collecting its own metrics
- Historical data preserved (30 days)
- Alerts fire about Prometheus being down

**Recovery:**
- Restart Prometheus on Server 1
- Data backfilled from federation

**Data Loss:** None (each server has local Prometheus)

---

### **Scenario 3: Entire Server 1 Down**

**Detection:**
- All services unreachable
- Alerts fire (from Server 2 or external monitoring)

**Response:**
- Access Server 2 Grafana immediately
- Server 2 shows its own metrics
- Lose visibility into Server 1 until recovery

**Recovery:**
- Bring Server 1 back online
- All services auto-start (restart: always)
- Historical data intact

**Downtime:** Server 1 monitoring lost until recovery

---

### **Scenario 4: Database Server Fails**

**Detection:**
- postgres_exporter shows down
- Database metrics unavailable

**Response:**
- Container and server monitoring still work
- Only database metrics affected

**This is isolated failure - monitoring infrastructure still works**

---

## 📋 Implementation Roadmap

### **Phase 1: Basic HA (Week 1) - CURRENT STATE**

✅ Server 1 monitors all servers
✅ Server 2 has backup Grafana
✅ Manual failover documented
✅ 30-day metric retention
✅ Alerts configured

**Status:** ✅ IMPLEMENTED

---

### **Phase 2: Shared Database (Week 2) - NEXT STEP**

**Tasks:**
1. Create Grafana database on PostgreSQL
2. Configure both Grafanas to use shared DB
3. Test dashboard sync
4. Document recovery procedures

**Outcome:** Both Grafanas always in sync

**Implementation time:** 2-3 hours

---

### **Phase 3: Automated Failover (Week 3)**

**Tasks:**
1. Set up nginx load balancer
2. Configure health checks
3. Test automatic failover
4. Update DNS or create monitoring.yourcompany.com

**Outcome:** Zero-touch failover

**Implementation time:** 3-4 hours

---

### **Phase 4: Prometheus Federation (Week 4)**

**Tasks:**
1. Configure Server 1 Prometheus to federate from Server 2
2. Server 1 becomes central metrics repository
3. Set up remote write (optional)
4. Configure long-term storage

**Outcome:** All metrics centralized on Server 1

**Implementation time:** 2-3 hours

---

### **Phase 5: Automated Backups (Ongoing)**

**Tasks:**
1. Dashboard export script (daily)
2. Prometheus snapshot script (weekly)
3. Configuration backup to git (automatic)
4. Test restore procedures monthly

**Outcome:** Disaster recovery capability

**Implementation time:** 1-2 hours + monthly testing

---

## 🎯 Recommended Implementation for Your Setup

### **For 2 Servers (Current):**

**Implement:**
- ✅ Phase 1: Already done!
- ✅ Phase 2: Shared database (NEXT)
- ⚠️ Phase 3: Load balancer (optional)
- ⚠️ Phase 4: Federation (optional)
- ✅ Phase 5: Backups (recommended)

---

### **For 3-5 Servers (Future):**

**Add:**
- ✅ Phase 3: Load balancer (necessary)
- ✅ Phase 4: Federation (recommended)

---

### **For 5+ Servers (Scale):**

**Consider:**
- Thanos or VictoriaMetrics for long-term storage
- Kubernetes for container orchestration
- Multiple Prometheus instances with sharding

---

## 🔧 Quick Wins (Implement Today)

### **1. Configure Server 2 Grafana as Full Backup (15 min)**

**On Server 2 Grafana (http://74.208.113.3:3000):**

1. Add Server 1 Prometheus as datasource:
   - Name: "Server 1 Prometheus"
   - URL: http://217.154.252.167:9090

2. Import all dashboards from Server 1

3. Test that you can see Server 1 metrics from Server 2

**Result:** If Server 1 fails, use Server 2 Grafana as backup!

---

### **2. Set Up Dashboard Auto-Sync (30 min)**

**Create sync script:**

```bash
#!/bin/bash
# /root/sync-dashboards.sh

# Export from Server 1
ssh root@217.154.252.167 "cd /root/Monitoring-System && git pull"

# Copy to Server 2
cd /root/Monitoring-System && git pull

# Restart Grafana to reload
docker-compose restart grafana

echo "Dashboards synced from git!"
```

**Run via cron every hour:**
```cron
0 * * * * /root/sync-dashboards.sh
```

**Result:** Dashboards stay in sync via git!

---

### **3. Create Health Check Monitoring (10 min)**

**Monitor the monitors!**

**Create alert in Grafana:**
```
Alert: Grafana Server 1 Down
Query: up{job="prometheus", instance="localhost:9090"}
Condition: < 1
Notification: Critical Team + Discord
```

**Result:** Get alerted if monitoring infrastructure fails!

---

## 💾 Backup & Restore Procedures

### **Backup Checklist (Run Weekly)**

```bash
# 1. Backup Grafana dashboards (automated via git)
cd /root/Monitoring-System
git add dashboards/
git commit -m "Weekly dashboard backup"
git push

# 2. Backup Prometheus data (manual)
docker exec prometheus wget -XPOST http://localhost:9090/api/v1/admin/tsdb/snapshot
SNAPSHOT=$(docker exec prometheus ls -t /prometheus/snapshots | head -1)
docker cp prometheus:/prometheus/snapshots/$SNAPSHOT ./backups/

# 3. Backup Grafana database
docker exec grafana tar -czf /var/lib/grafana/grafana-backup.tar.gz /var/lib/grafana/
docker cp grafana:/var/lib/grafana/grafana-backup.tar.gz ./backups/

# 4. Backup configs
tar -czf backups/configs-$(date +%Y%m%d).tar.gz config/

# 5. Upload to remote storage
scp -r backups/ backup-server:/backups/monitoring/
```

---

### **Restore Procedures**

**If Server 1 completely destroyed:**

```bash
# 1. Deploy fresh Ubuntu server
# 2. Install Docker
# 3. Clone repository
git clone https://github.com/Fandom-Agency/Monitoring-System.git
cd Monitoring-System

# 4. Restore configs (if custom changes)
tar -xzf backups/configs-latest.tar.gz

# 5. Start services
docker-compose up -d

# 6. Restore Grafana data (if needed)
docker cp backups/grafana-backup.tar.gz grafana:/tmp/
docker exec grafana tar -xzf /tmp/grafana-backup.tar.gz -C /

# 7. Verify
curl http://localhost:3000/api/health
```

**Recovery Time:** 15-30 minutes

---

## 🧪 Testing Failover

### **Test 1: Grafana Failover**

```bash
# On Server 1
docker stop grafana

# Verify:
# - Can access Server 2 Grafana (http://74.208.113.3:3000)
# - Dashboards visible
# - Data showing

# Restore
docker start grafana
```

---

### **Test 2: Full Server 1 Failure**

```bash
# Simulate Server 1 total failure
ssh root@217.154.252.167
systemctl stop docker

# Verify:
# - Server 2 Grafana still works
# - Can see Server 2 metrics
# - Alerts fired about Server 1 being down

# Restore
systemctl start docker
```

---

### **Test 3: Prometheus Failure**

```bash
# Stop Prometheus
docker stop prometheus

# Verify:
# - Grafana still accessible
# - Shows last known data
# - Alert fires

# Restore
docker start prometheus
```

---

## 📊 Monitoring the Monitors (Meta-Monitoring)

**Create external monitoring:**

**Use UptimeRobot or similar:**
- Monitor: http://217.154.252.167:3000
- Monitor: http://74.208.113.3:3000
- Check every: 5 minutes
- Alert if down: SMS/Email/Slack

**Or use Blackbox exporter:**
```yaml
- job_name: 'blackbox_grafana'
  metrics_path: /probe
  params:
    module: [http_2xx]
  static_configs:
    - targets:
      - http://217.154.252.167:3000
      - http://74.208.113.3:3000
```

---

## ✅ Summary: What You Should Implement

**Immediate (This Week):**
1. ✅ Configure Server 2 Grafana as backup (15 min)
2. ✅ Set up dashboard sync via git (30 min)
3. ✅ Document both Grafana URLs for team
4. ✅ Test manual failover

**Next Week:**
1. Shared PostgreSQL database for Grafanas (2-3 hours)
2. Automated backup scripts (1 hour)

**Future (When scaling to 3+ servers):**
1. Load balancer (nginx or HAProxy)
2. Prometheus federation
3. External monitoring (UptimeRobot)

---

## 🎯 Current Reliability Status

**What you have NOW:**
- ✅ Monitoring works if Server 2 fails (Server 1 continues)
- ✅ 30-day metric retention
- ✅ Alerts working (Discord + Gmail)
- ✅ Manual backup available (Server 2 Grafana)

**What you're missing:**
- ⚠️ If Server 1 fails, need manual switch to Server 2
- ⚠️ Dashboards not auto-synced between servers
- ⚠️ No automated backups

---

## 📞 Reliability Contacts

**Primary Monitoring:**
- URL: http://217.154.252.167:3000
- Credentials: admin / SecurePass2024!

**Backup Monitoring:**
- URL: http://74.208.113.3:3000
- Credentials: admin / SecurePass2024! (should be same if using shared DB)

**Escalation:**
- If both fail: Check external monitoring or contact hosting provider

---

## 🏆 Success Criteria

**You have reliable monitoring when:**
- ✅ Any single server can fail without losing monitoring
- ✅ Historical data preserved during failures
- ✅ Failover < 2 minutes
- ✅ Team knows backup URLs
- ✅ Automated backups running
- ✅ Recovery procedures documented and tested

---

**Current Status: 80% Reliable** (manual failover, no auto-sync)
**Target: 99% Reliable** (automated failover, shared DB, backups)
