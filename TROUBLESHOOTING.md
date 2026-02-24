# 🔧 Troubleshooting Guide

## Quick Diagnosis

```bash
make status  # Are services running?
make logs    # What's the error?
```

---

## Problem: Grafana Won't Open

### Symptom
- http://217.154.252.167:3000 doesn't load
- "Connection refused" or "Unable to connect" error

### Fix
```bash
# Check if Grafana is running
docker compose ps | grep grafana

# If not running, start it
make up-all

# Check logs for errors
make logs-grafana
```

### Common Causes
- ❌ Docker not running → `sudo systemctl start docker`
- ❌ Port 3000 in use → `sudo lsof -i :3000` (kill the process)
- ❌ Container crashed → Check logs above
- ❌ Firewall blocking port 3000 → `sudo ufw allow 3000` or check firewall rules

---

## Problem: Dashboards Show "No Data"

### Symptom
- Grafana opens fine
- Dashboards are empty or show "No data"

### Fix
```bash
# Check if metrics are being collected
curl http://localhost:9187/metrics | grep pg_up

# Should show: pg_up 1
# If shows: pg_up 0 or error → Database connection issue
```

**Note:** If accessing from your local machine, use `curl http://217.154.252.167:9187/metrics | grep pg_up`

### Debug Steps
```bash
# 1. Check exporter logs
make logs-exporter

# 2. Look for this error:
# "connection refused" or "authentication failed"

# 3. Verify database is reachable
telnet 217.154.252.167 6432
# Should connect. Press Ctrl+] then type "quit"
```

### Common Causes
- ❌ Database server down at 217.154.252.167
- ❌ Port 6432 blocked by firewall
- ❌ Wrong password in docker-compose.yml (line 14)
- ❌ Need to wait 15-30 seconds after startup

---

## Problem: Service Keeps Restarting

### Symptom
```bash
make status
# Shows: postgres_exporter   Restarting   0 seconds ago
```

### Fix
```bash
# See why it's crashing
docker compose logs postgres_exporter --tail 50

# Common error messages:
```

**Error: "connection refused to 217.154.252.167:6432"**
→ Database server unreachable

**Error: "password authentication failed"**
→ Wrong password in docker-compose.yml line 14

**Error: "could not read queries.yaml"**
→ File missing or wrong path

### Force Restart
```bash
make down
make up-all
```

---

## Problem: High Memory/CPU Usage

### Check What's Using Resources
```bash
docker stats

# Shows real-time usage per container
# Press Ctrl+C to exit
```

### If Prometheus is using too much memory
```bash
# Reduce retention from 30 days to 15 days
# Edit docker-compose.yml line 42:
'--storage.tsdb.retention.time=15d'

# Restart
make restart
```

### If cAdvisor is using too much CPU
```bash
# It's monitoring ALL Docker containers
# If you don't need container monitoring, disable it:
# Comment out lines 141-167 in docker-compose.yml
```

---

## Problem: Disk Space Full

### Check Disk Usage
```bash
df -h  # Overall disk space
docker system df  # Docker disk usage
```

### Free Up Space
```bash
# Clean old Docker images/containers
docker system prune -a

# WARNING: This deletes unused Docker data
# The monitoring stack data is safe (in volumes)
```

### Reduce Data Retention
```bash
# Edit docker-compose.yml
# Line 42: Change from 30d to 15d or 7d
'--storage.tsdb.retention.time=15d'

make restart
```

---

## Problem: Can't Login to Grafana

### Forgot Password?
```bash
# Reset to default password
docker compose exec grafana grafana-cli admin reset-admin-password SecurePass2024!

# Now login with: admin / SecurePass2024!
```

### Wrong Username?
Default is: `admin`

Check your settings:
```bash
grep GRAFANA docker-compose.yml
```

---

## Problem: Missing Dashboards

### Check Dashboard Count
- Login to Grafana
- Click menu (☰) top left
- Click "Dashboards"
- Should see 5 dashboards

### If Missing, Reload Them
```bash
# Check if dashboard files exist
ls dashboards/*.json

# Should show 5 files
# If files missing → contact backend team

# Restart Grafana to reload
docker compose restart grafana
```

---

## Problem: Alerts Not Working

### Check Alert Rules
- Go to: http://217.154.252.167:9090/alerts
- Should see ~12 alert rules

### If No Rules Shown
```bash
# Check Prometheus config
make check-config

# If error, contact backend team
# Don't edit config files yourself
```

---

## Problem: Database Password Changed

### Update Connection String
```bash
# Edit docker-compose.yml line 14
# Change: Fandom123%40 to NewPassword%40
# (%40 is the @ symbol URL-encoded)

# Restart
make restart
```

### Password Special Characters
Encode these characters:
- `@` → `%40`
- `#` → `%23`
- `%` → `%25`
- `&` → `%26`

Example: `Pass@123` → `Pass%40123`

---

## Problem: "Port Already in Use"

### Check Which Ports are Used
```bash
sudo lsof -i :3000  # Grafana
sudo lsof -i :9090  # Prometheus
sudo lsof -i :9187  # Exporter
```

### Fix: Change Ports
Edit `docker-compose.yml` and change the **first** number:

```yaml
# Original
ports:
  - "3000:3000"

# Change to
ports:
  - "3001:3000"  # Now Grafana is on port 3001
```

Then: `make restart`

---

## Problem: "Permission Denied" Errors

### Fix Prometheus Permissions
```bash
sudo chown -R 65534:65534 config/prometheus/
make restart
```

### Fix Grafana Permissions
```bash
sudo chown -R 472:472 grafana-provisioning/
make restart
```

---

## Emergency: Reset Everything

**⚠️ WARNING: Deletes all monitoring history!**

```bash
# Stop and remove everything
make down

# Delete all data
docker volume rm prometheus_data grafana_data loki_data

# Start fresh
make up-all
```

---

## Check Service Health

### Individual Service Checks

**Grafana:**
```bash
curl http://localhost:3000/api/health
# Should return: {"database": "ok"}
```

**Prometheus:**
```bash
curl http://localhost:9090/-/healthy
# Should return: Prometheus is Healthy.
```

**Exporter:**
```bash
curl http://localhost:9187/metrics | grep pg_up
# Should show: pg_up 1
```

**Note:** Run these commands on the server itself. From your local machine, replace `localhost` with `217.154.252.167`

---

## Still Not Working?

### Collect Debug Info
```bash
# Save all logs
make logs > debug_logs.txt

# Save service status
make status > debug_status.txt

# Save metrics
make metrics > debug_metrics.txt
```

Send these 3 files to backend team with description of the problem.

---

## Quick Reference: Log Locations

```bash
# Application logs (in containers)
docker compose logs [service-name]

# System logs
journalctl -u docker

# Container inspect
docker inspect [container-name]
```

---

## Prevention Tips

✅ **Run daily:** `make status` - catch problems early

✅ **Monitor disk space:** `df -h` - before it fills up

✅ **Check Grafana weekly** - make sure data is coming in

✅ **Keep Docker updated:** `sudo apt update && sudo apt upgrade docker-ce`

✅ **Backup configurations:** Copy `docker-compose.yml` and `config/` folder to safe place

---

**Most problems are solved by:**
1. `make restart` (70% of issues)
2. Checking logs with `make logs` (25% of issues)
3. Database connectivity (5% of issues)
