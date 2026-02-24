# 📗 Operations Runbook - Day-to-Day Tasks

## Daily Health Check (5 minutes)

### Morning Routine ☕
```bash
# 1. Check all services are running
make status

# Expected: All services "Up (healthy)"
```

### 2. Open Grafana Dashboard
- Go to: http://217.154.252.167:3000
- Open: **PostgreSQL Dashboard**

### 3. Quick Visual Check
Look at these 4 metrics:

| Metric | Healthy Range | ⚠️ Warning |
|--------|--------------|-----------|
| **Connection Usage %** | < 70% | > 80% |
| **Cache Hit Ratio** | > 95% | < 90% |
| **Active Connections** | Steady line | Constant spikes |
| **Transaction Rate** | Steady pattern | Sudden drops to zero |

**If all green → You're done! ✅**

**If warnings → See "Alert Response" section below**

---

## Weekly Tasks (15 minutes)

### Monday: Review Slow Queries
1. Open **Query Analytics Dashboard**
2. Check "Top Queries by Duration" panel
3. Any query > 5 seconds → Report to backend team

### Wednesday: Security Check
1. Open **Security Monitoring Dashboard**
2. Check "Failed Login Attempts" - should be 0
3. Review "Active Connections by User" - should recognize all users

### Friday: Capacity Planning
1. Open **Server Hardware Dashboard**
2. Check disk space trend
3. If disk > 80% → Plan cleanup or expansion

---

## Monthly Tasks (30 minutes)

### Check Data Retention
```bash
# See how much space monitoring uses
docker system df -v | grep monitoring

# If volumes > 10GB, consider reducing retention:
# Edit docker-compose.yml line 42
# Change from 30d to 15d
```

### Export Dashboards (Backup)
```bash
make export-dashboards

# Copy dashboards/export/ to backup location
```

### Review Alert Thresholds
- Open: http://217.154.252.167:9090/alerts
- Check if alerts are too sensitive or not sensitive enough
- Adjust thresholds in `config/prometheus/alerts.yml` if needed

---

## Alert Response Procedures

### 🔴 CRITICAL: PostgreSQL Down

**Alert Message:** "PostgreSQL is DOWN"

**Immediate Actions:**
```bash
# 1. Check if database server is reachable
telnet 217.154.252.167 6432

# If connects → Database is up, exporter issue
# If fails → Database is down
```

**If Database Down:**
1. SSH to database server: `ssh user@217.154.252.167`
2. Check PostgreSQL status: `sudo systemctl status postgresql`
3. If stopped: `sudo systemctl start postgresql`
4. Escalate to backend team if won't start

**If Exporter Issue:**
```bash
make logs-exporter
# Look for connection errors
# Restart exporter: docker compose restart postgres_exporter
```

---

### 🔴 CRITICAL: Connection Exhaustion

**Alert Message:** "Connection usage > 95%"

**Immediate Actions:**
```bash
# 1. Check current connections
make metrics | grep connections

# 2. Open Query Analytics Dashboard
# Look for stuck/idle transactions
```

**Resolution:**
1. Kill idle transactions (coordinate with backend team)
2. Or increase `max_connections` in PostgreSQL config
3. Investigate application connection pooling

**Temporary Fix:**
- Restart application servers (not database) to release connections

---

### 🟡 WARNING: High Connections

**Alert Message:** "Connection usage > 80%"

**Actions:**
1. Monitor trend - is it growing?
2. Check if normal business hours spike (expected) or unusual
3. If growing continuously → Investigate connection leaks

**Report to backend team:**
- Current connection count
- Time when spike started
- Screenshot of connection graph

---

### 🟡 WARNING: Slow Queries

**Alert Message:** "Query running > 30 seconds"

**Actions:**
```bash
# Find the slow query
# Open: http://217.154.252.167:3000
# Dashboard: Query Analytics
# Panel: "Longest Running Query"
```

**Report to backend team:**
- Query text (from dashboard)
- How long it's been running
- Database it's running on (postgres or fandom_tracking)

**Don't kill queries yourself** - let backend team decide

---

### 🟡 WARNING: Low Cache Hit Ratio

**Alert Message:** "Cache hit ratio < 90%"

**What this means:**
Database is reading from disk instead of memory → Slow performance

**Actions:**
1. Check if alert is during backup hours (expected)
2. If during business hours → Possible issue

**Long-term fix (requires planning):**
- Increase `shared_buffers` in PostgreSQL config
- Or add more RAM to database server

**Report to backend team** with screenshot of cache hit ratio graph

---

### 🟡 WARNING: Table Bloat

**Alert Message:** "Table has > 100k dead tuples"

**What this means:**
Table has lots of deleted/updated rows that need cleanup

**Actions:**
```bash
# Note which table from alert
# Report to backend team

# They will run:
# VACUUM ANALYZE table_name;
```

**Don't run VACUUM yourself** during business hours - can cause slowness

---

## Maintenance Windows

### Before Maintenance
```bash
# 1. Export current dashboards
make export-dashboards

# 2. Backup current config
tar -czf backup-$(date +%Y%m%d).tar.gz config/ docker-compose.yml

# 3. Stop monitoring (doesn't affect database)
make down
```

### After Maintenance
```bash
# 1. Start services
make up-all

# 2. Verify health
make status

# 3. Check metrics flowing
make metrics

# 4. Open Grafana and verify dashboards show data
```

### If Maintenance Failed
```bash
# Restore from backup
tar -xzf backup-YYYYMMDD.tar.gz

# Restart
make up-all
```

---

## Updating the Stack

### Safe Update Procedure

**1. Check current version:**
```bash
docker compose images
```

**2. Backup first:**
```bash
make export-dashboards
tar -czf backup-before-update.tar.gz config/ grafana-provisioning/ dashboards/
```

**3. Update images:**
```bash
make down
docker compose pull
make up-all
```

**4. Verify:**
```bash
make status
# Check Grafana still works
# Check dashboards still show data
```

**5. If broken, rollback:**
```bash
make down
# Restore backup
tar -xzf backup-before-update.tar.gz
make up-all
```

---

## Log Management

### View Recent Logs
```bash
make logs              # All services (last 100 lines)
make logs-grafana      # Just Grafana
make logs-prometheus   # Just Prometheus
make logs-exporter     # Just metrics collector
```

### Save Logs for Analysis
```bash
# Save last 1000 lines
docker compose logs --tail 1000 > logs-$(date +%Y%m%d).txt
```

### Clear Old Logs
Docker handles this automatically, but if containers have too many logs:
```bash
# Rotate logs
docker compose down
docker compose up -d
```

---

## Performance Tuning

### If Prometheus Uses Too Much Memory
```bash
# Edit docker-compose.yml line 42
# Reduce retention:
--storage.tsdb.retention.time=15d  # Instead of 30d

make restart
```

### If Grafana is Slow
```bash
# Increase Grafana memory limit
# Edit docker-compose.yml, add under grafana service:
deploy:
  resources:
    limits:
      memory: 1G
    reservations:
      memory: 512M

make restart
```

---

## Disaster Recovery

### Scenario: Lost All Data

**You have backups:**
```bash
# 1. Fresh start
make down
docker volume rm prometheus_data grafana_data loki_data

# 2. Restore configs
tar -xzf backup-latest.tar.gz

# 3. Start services
make up-all

# 4. Import dashboards
make import-dashboards
```

**No backups:**
- All configuration files are in git repository
- Dashboards will auto-load from `dashboards/` folder
- You only lose historical metrics (can't get back)

---

## Contact & Escalation

### Level 1: You can fix
- Services not running → `make restart`
- Can't access Grafana → Check docker, restart
- High memory usage → Reduce retention

### Level 2: Backend team
- Slow queries → They optimize
- Connection issues → They fix application
- Table bloat → They run VACUUM
- Password changes → They provide new credentials

### Level 3: Database admin
- Database server down
- Disk space full on database server
- PostgreSQL configuration changes

---

## Quick Command Reference

```bash
# Health & Status
make status          # Are services running?
make metrics         # Are metrics flowing?

# Logs & Debug
make logs           # What's happening?
make logs-exporter  # Database connection issues?

# Operations
make restart        # Restart everything
make down          # Stop everything
make up-all        # Start everything

# Testing
make test          # Verify monitoring works

# Backup
make export-dashboards  # Save Grafana dashboards
```

---

## Best Practices

✅ **DO:**
- Check `make status` daily
- Review Grafana dashboards weekly
- Export dashboards monthly (backup)
- Report alerts to backend team
- Keep Docker updated

❌ **DON'T:**
- Delete Docker volumes (contains history)
- Edit config files without backup
- Run `make clean` (deletes everything)
- Kill PostgreSQL queries yourself
- Change database passwords without updating docker-compose.yml

---

**Remember:** When in doubt, check logs first:
```bash
make logs
```

Most issues show error messages in logs within the last 100 lines.
