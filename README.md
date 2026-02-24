# PostgreSQL Monitoring Stack - DevOps Documentation

## 📋 What is This?

This is a **complete monitoring solution** for your PostgreSQL database running at `217.154.252.167:6432`. It tracks performance, queries, connections, and health in real-time with beautiful dashboards.

**Think of it as:** Your database's health monitoring system - like a fitness tracker, but for PostgreSQL.

---

## 🛠 Tech Stack (What's Inside)

| Tool | Purpose | Access |
|------|---------|--------|
| **Grafana** | Beautiful dashboards - your main interface | http://217.154.252.167:3000 |
| **Prometheus** | Stores all metrics data (like a time-series database) | http://217.154.252.167:9090 |
| **postgres_exporter** | Collects metrics from PostgreSQL | http://217.154.252.167:9187/metrics |
| **Loki + Promtail** | Collects and stores logs | http://217.154.252.167:3100 |
| **cAdvisor** | Monitors Docker containers | http://217.154.252.167:8080 |

**Monitored Databases:**
- `postgres` (main database)
- `fandom_tracking` (tracking database)

---

## 🚀 Quick Start (3 Steps)

### 1️⃣ Start Everything
```bash
make up-all
```
That's it! All services will start in 10-15 seconds.

### 2️⃣ Check Everything is Running
```bash
make status
```
You should see all services as "Up" and "healthy".

### 3️⃣ Open Grafana
Go to: **http://217.154.252.167:3000**
- Username: `admin`
- Password: `SecurePass2024!`

You'll see 5 dashboards ready to use. Done! ✅

---

## 🔑 Access & Credentials

### Main Dashboard (Grafana)
- **URL:** http://217.154.252.167:3000
- **Username:** `admin`
- **Password:** `SecurePass2024!`
- **Change password:** Click your profile (bottom left) → Preferences → Change Password

### Database Being Monitored
- **Host:** 217.154.252.167
- **Port:** 6432
- **User:** postgres
- **Password:** `Fandom123@`
- **Databases:** `postgres`, `fandom_tracking`

### Other Services (Usually don't need to access)
- Prometheus: http://217.154.252.167:9090 (raw metrics)
- Metrics endpoint: http://217.154.252.167:9187/metrics (technical data)
- Container monitoring: http://217.154.252.167:8080

---

## 📊 Dashboards Explained (What Each Dashboard Does)

When you open Grafana, you'll see these 5 dashboards:

### 1. **PostgreSQL Dashboard** (Main Overview)
**What it shows:**
- How many connections are active right now
- Database size and growth
- Transaction speed (commits/rollbacks per second)
- Cache performance (how often data is in memory vs disk)
- Active vs idle connections

**When to use:** Daily health check - open this every morning to see if database is healthy.

**What to watch:**
- ⚠️ **Connections >80%** = Database getting busy
- ⚠️ **Cache hit ratio <90%** = Database might be slow
- ⚠️ **High rollback rate** = Application errors

---

### 2. **Query Analytics Dashboard** (Query Performance)
**What it shows:**
- Slowest queries running right now
- Which queries are executed most often
- Average query execution time
- Top 50 queries with their performance stats

**When to use:** When users complain "the app is slow" - check which queries are taking too long.

**What to watch:**
- ⚠️ **Queries >5 seconds** = Something is wrong
- ⚠️ **Same query repeated 1000s of times** = Application bug
- ⚠️ **Increasing execution time** = Database needs optimization

---

### 3. **Security Monitoring Dashboard** (Access & Security)
**What it shows:**
- Failed login attempts
- Which users are connecting
- Connection sources (IP addresses)
- Unusual access patterns

**When to use:** Weekly security review or when you suspect unauthorized access.

**What to watch:**
- ⚠️ **Failed login attempts** = Someone trying to break in
- ⚠️ **Unknown IP addresses** = Unauthorized access
- ⚠️ **Connections at odd hours** = Check if legitimate

---

### 4. **Server Hardware Dashboard** (System Resources)
**What it shows:**
- CPU usage
- Memory usage
- Disk space
- Network traffic

**When to use:** When database is slow or before planning capacity upgrades.

**What to watch:**
- ⚠️ **CPU >80%** = Server struggling
- ⚠️ **Memory >90%** = Need more RAM
- ⚠️ **Disk >85%** = Clean up or expand storage

---

### 5. **Docker Monitoring Dashboard** (Container Health)
**What it shows:**
- Memory/CPU usage per container
- Which monitoring services are running
- Container restart counts

**When to use:** When monitoring stack itself has issues.

**What to watch:**
- ⚠️ **Container restarts** = Service crashing
- ⚠️ **High memory usage** = Container needs limits

---

## 📁 Configuration Files (What They Do)

You rarely need to edit these, but here's what each does:

```
config/
├── prometheus/
│   ├── prometheus.yml          # What to monitor and how often (every 15 seconds)
│   ├── alerts.yml             # Alert rules (when to send warnings)
│   └── recording-rules.yml    # Pre-calculated metrics (for speed)
│
├── postgres-exporter/
│   └── queries.yaml           # Custom database queries for metrics
│
└── loki/
    ├── loki.yml              # Log storage settings
    └── promtail.yml          # Which logs to collect

grafana-provisioning/
├── datasources/              # Auto-connect Grafana to Prometheus & Loki
└── dashboards/               # Auto-load dashboards on startup

dashboards/                   # The 5 dashboard JSON files
```

**Important:** Don't delete any config files. If you need to change something, ask backend team first.

---

## 🎯 Common Daily Tasks

### ✅ Check if Everything is Healthy
```bash
make status
```
All services should show "Up (healthy)".

### ✅ View Logs (if something is wrong)
```bash
make logs              # All services
make logs-grafana      # Just Grafana
make logs-prometheus   # Just Prometheus
make logs-exporter     # Just database metrics collector
```

### ✅ Restart Everything
```bash
make restart
```

### ✅ Stop Everything
```bash
make down
```

### ✅ Check Current Metrics
```bash
make metrics
```
Shows if database metrics are being collected.

---

## 🧪 Testing (Optional - To Verify It's Working)

Want to see if monitoring actually works? Run a load test:

```bash
make test
```

This opens a menu. Try option **2** (Connection Spike Test):
1. It creates 50 database connections
2. Go to Grafana → PostgreSQL Dashboard
3. You'll see "Active Connections" graph spike up in real-time
4. Proves monitoring is working!

---

## 🔧 How It All Works (Simple Explanation)

```
PostgreSQL Database (217.154.252.167:6432)
           ↓
    [postgres_exporter] ← Connects to DB every 15 seconds, extracts metrics
           ↓
    [Prometheus] ← Stores metrics data (keeps 30 days of history)
           ↓
    [Grafana] ← Reads from Prometheus, shows beautiful dashboards
           ↑
        YOU ← View dashboards, see alerts, monitor health
```

**In plain English:**
1. **postgres_exporter** asks the database: "How many connections? How fast are queries?"
2. **Prometheus** saves those answers every 15 seconds
3. **Grafana** creates graphs and dashboards from that data
4. **You** open Grafana to see everything visually

---

## ⚠️ Alerts Explained

The system automatically watches for problems:

### 🔴 Critical Alerts (Fix IMMEDIATELY)
- **PostgreSQL Down** - Database completely stopped
- **Connections >95%** - Database about to refuse connections
- **Transaction ID wraparound** - Database corruption risk

### 🟡 Warning Alerts (Fix Soon)
- **Connections >80%** - Getting busy
- **Slow queries >30 seconds** - Performance issue
- **Cache hit ratio <90%** - Database might need more memory
- **Deadlocks detected** - Application locking issues
- **Idle transactions >5 for 10 minutes** - App not closing connections
- **Table bloat >100k dead rows** - Need VACUUM

### 🔵 Info Alerts (Good to Know)
- **Frequent checkpoints** - Might need config tuning
- **Database growing >1GB/hour** - Monitor disk space

**Where to see alerts:** Prometheus → http://217.154.252.167:9090/alerts

---

## 🆘 Troubleshooting

### Problem: Can't access Grafana
```bash
# Check if services are running
make status

# If not running
make up-all

# Still not working? Check logs
make logs-grafana
```

### Problem: No data in dashboards
```bash
# Check if metrics are being collected
make metrics

# Should show PostgreSQL metrics
# If empty, check exporter logs
make logs-exporter
```

### Problem: Dashboard shows "No Data"
**Likely cause:** Database connection issue

Check postgres_exporter logs:
```bash
make logs-exporter
```

Look for connection errors to `217.154.252.167:6432`.

### Problem: Container keeps restarting
```bash
# See what's crashing
docker compose ps

# Check why it's restarting
docker compose logs [service-name]
```

### Problem: Can't access from outside server
- Ensure firewall allows port 3000
- Check if Docker is binding to 0.0.0.0 (all interfaces)

---

## 💾 Data Storage & Backup

**Where data is stored:**
- Prometheus data: Docker volume `prometheus_data` (30 days retention)
- Grafana settings: Docker volume `grafana_data`
- Loki logs: Docker volume `loki_data`

**To backup:**
```bash
# Backup Grafana dashboards
make export-dashboards
# Saves to dashboards/export/
```

**⚠️ WARNING:** Running `make clean` deletes ALL data including history!

---

## 🔒 Security Notes

1. **Change default password** after first Grafana login
2. Grafana is accessible at `217.154.252.167:3000` - ensure firewall rules are configured
3. Database credentials are in `docker-compose.yml` (line 14)
4. For production: Consider enabling AlertManager (currently disabled)
5. Consider adding HTTPS/SSL via reverse proxy (nginx/caddy) for production

---

## 📞 Need Help?

**Check logs first:**
```bash
make logs
```

**Common issues are usually:**
- Database connection (check if 217.154.252.167:6432 is reachable)
- Docker not running (`sudo systemctl start docker`)
- Port conflicts (3000, 9090 already in use)

**For advanced help:**
- Full technical docs: See `CLAUDE.md` file
- Configuration details: Ask backend team

---

## 🎓 Quick Reference Card

```bash
# DAILY COMMANDS
make status          # Check health
make logs           # View what's happening

# WHEN NEEDED
make restart        # Restart all services
make down          # Stop everything
make up-all        # Start everything
make test          # Run performance test

# RARELY USED
make clean         # ⚠️ DELETE EVERYTHING (including data!)
make metrics       # Check if metrics working
make check-config  # Validate Prometheus config
```

---

## ✅ Checklist for New DevOps Engineer

- [ ] Can access Grafana (http://217.154.252.167:3000)
- [ ] Changed default Grafana password
- [ ] All 5 dashboards are visible
- [ ] Ran `make test` and saw data in dashboards
- [ ] Bookmarked Grafana URL
- [ ] Know how to run `make status` and `make logs`
- [ ] Read the "Alerts Explained" section
- [ ] Understand what each dashboard shows

**You're ready!** 🚀

---

**Last Updated:** October 2025
**Maintained By:** DevOps Team
**Original Setup:** Backend Team
