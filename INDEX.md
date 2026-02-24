# 📚 Documentation Index

## Start Here

**New to this project?** → Read in this order:

1. **[QUICKSTART.md](QUICKSTART.md)** (2 min read)
   - Get monitoring running in 3 commands
   - See your first dashboard
   - Verify it's working

2. **[README.md](README.md)** (15 min read)
   - Complete overview of what this is
   - How everything works
   - Dashboard explanations
   - Common tasks

3. **[OPERATIONS-RUNBOOK.md](OPERATIONS-RUNBOOK.md)** (bookmark this!)
   - Daily/weekly/monthly tasks
   - Alert response procedures
   - Quick command reference

---

## Documentation Files

### 📗 Core Documentation

| File | Purpose | When to Read |
|------|---------|--------------|
| **README.md** | Main documentation | First time setup |
| **QUICKSTART.md** | Get started in 2 minutes | Need quick start |
| **CLAUDE.md** | Technical reference | Deep dive into architecture |

### 🔧 Operational Guides

| File | Purpose | When to Use |
|------|---------|-------------|
| **OPERATIONS-RUNBOOK.md** | Day-to-day operations | Daily reference |
| **TROUBLESHOOTING.md** | Fix common problems | When something breaks |
| **ARCHITECTURE.md** | How it all works | Understanding the system |

---

## Quick Navigation

### "I want to..."

**...start the monitoring stack**
→ [QUICKSTART.md - Start the Stack](QUICKSTART.md#start-the-stack)

**...understand what I'm monitoring**
→ [README.md - What is This?](README.md#-what-is-this)

**...know what each dashboard shows**
→ [README.md - Dashboards Explained](README.md#-dashboards-explained-what-each-dashboard-does)

**...respond to an alert**
→ [OPERATIONS-RUNBOOK.md - Alert Response](OPERATIONS-RUNBOOK.md#alert-response-procedures)

**...do my daily health check**
→ [OPERATIONS-RUNBOOK.md - Daily Health Check](OPERATIONS-RUNBOOK.md#daily-health-check-5-minutes)

**...fix "No Data" in dashboards**
→ [TROUBLESHOOTING.md - Dashboards Show No Data](TROUBLESHOOTING.md#problem-dashboards-show-no-data)

**...understand how it works technically**
→ [ARCHITECTURE.md - System Diagram](ARCHITECTURE.md#system-diagram)

**...see all available commands**
→ [README.md - Common Daily Tasks](README.md#-common-daily-tasks)

**...know who to contact**
→ [OPERATIONS-RUNBOOK.md - Contact & Escalation](OPERATIONS-RUNBOOK.md#contact--escalation)

---

## By Role

### 👨‍💼 DevOps Manager
**What you need:**
- [README.md](README.md) - Overview of capabilities
- [OPERATIONS-RUNBOOK.md - Monthly Tasks](OPERATIONS-RUNBOOK.md#monthly-tasks-30-minutes)
- [ARCHITECTURE.md - Performance Characteristics](ARCHITECTURE.md#performance-characteristics)

### 👨‍🔧 DevOps Engineer (On-call)
**What you need:**
- [QUICKSTART.md](QUICKSTART.md) - Bookmark for quick access
- [OPERATIONS-RUNBOOK.md - Daily Health Check](OPERATIONS-RUNBOOK.md#daily-health-check-5-minutes)
- [OPERATIONS-RUNBOOK.md - Alert Response](OPERATIONS-RUNBOOK.md#alert-response-procedures)
- [TROUBLESHOOTING.md](TROUBLESHOOTING.md) - Keep this open

### 👨‍💻 New Team Member
**Start here:**
1. [QUICKSTART.md](QUICKSTART.md) - Get it running
2. [README.md](README.md) - Understand what it does
3. [README.md - Checklist for New DevOps Engineer](README.md#-checklist-for-new-devops-engineer)

---

## By Task

### Setup & Installation
- [QUICKSTART.md - Quick Start](QUICKSTART.md#-quick-start---2-minutes-to-monitoring)
- [README.md - Quick Start (3 Steps)](README.md#-quick-start-3-steps)
- [README.md - Access & Credentials](README.md#-access--credentials)

### Daily Operations
- [OPERATIONS-RUNBOOK.md - Daily Health Check](OPERATIONS-RUNBOOK.md#daily-health-check-5-minutes)
- [OPERATIONS-RUNBOOK.md - Weekly Tasks](OPERATIONS-RUNBOOK.md#weekly-tasks-15-minutes)
- [OPERATIONS-RUNBOOK.md - Quick Command Reference](OPERATIONS-RUNBOOK.md#quick-command-reference)

### Incident Response
- [OPERATIONS-RUNBOOK.md - Alert Response Procedures](OPERATIONS-RUNBOOK.md#alert-response-procedures)
- [TROUBLESHOOTING.md - Quick Diagnosis](TROUBLESHOOTING.md#quick-diagnosis)
- [README.md - Alerts Explained](README.md#️-alerts-explained)

### Understanding the System
- [ARCHITECTURE.md - System Diagram](ARCHITECTURE.md#system-diagram)
- [ARCHITECTURE.md - Data Flow](ARCHITECTURE.md#data-flow-step-by-step)
- [ARCHITECTURE.md - Components Deep Dive](ARCHITECTURE.md#components-deep-dive)
- [README.md - How It All Works](README.md#-how-it-all-works-simple-explanation)

### Troubleshooting
- [TROUBLESHOOTING.md - All Problems](TROUBLESHOOTING.md)
- [TROUBLESHOOTING.md - Emergency Reset](TROUBLESHOOTING.md#emergency-reset-everything)
- [TROUBLESHOOTING.md - Service Health Checks](TROUBLESHOOTING.md#check-service-health)

### Configuration
- [ARCHITECTURE.md - Configuration Files Map](ARCHITECTURE.md#configuration-files-map)
- [CLAUDE.md - Service Configuration](CLAUDE.md#service-configuration)
- [CLAUDE.md - Important Implementation Details](CLAUDE.md#important-implementation-details)

### Maintenance
- [OPERATIONS-RUNBOOK.md - Maintenance Windows](OPERATIONS-RUNBOOK.md#maintenance-windows)
- [OPERATIONS-RUNBOOK.md - Updating the Stack](OPERATIONS-RUNBOOK.md#updating-the-stack)
- [OPERATIONS-RUNBOOK.md - Monthly Tasks](OPERATIONS-RUNBOOK.md#monthly-tasks-30-minutes)

---

## By Problem

### "Nothing works"
1. [TROUBLESHOOTING.md - Quick Diagnosis](TROUBLESHOOTING.md#quick-diagnosis)
2. [TROUBLESHOOTING.md - Emergency Reset](TROUBLESHOOTING.md#emergency-reset-everything)

### "Can't access Grafana"
→ [TROUBLESHOOTING.md - Grafana Won't Open](TROUBLESHOOTING.md#problem-grafana-wont-open)

### "Dashboards are empty"
→ [TROUBLESHOOTING.md - Dashboards Show No Data](TROUBLESHOOTING.md#problem-dashboards-show-no-data)

### "Service keeps restarting"
→ [TROUBLESHOOTING.md - Service Keeps Restarting](TROUBLESHOOTING.md#problem-service-keeps-restarting)

### "Out of disk space"
→ [TROUBLESHOOTING.md - Disk Space Full](TROUBLESHOOTING.md#problem-disk-space-full)

### "Got an alert"
→ [OPERATIONS-RUNBOOK.md - Alert Response](OPERATIONS-RUNBOOK.md#alert-response-procedures)

### "Forgot Grafana password"
→ [TROUBLESHOOTING.md - Can't Login to Grafana](TROUBLESHOOTING.md#problem-cant-login-to-grafana)

### "Database password changed"
→ [TROUBLESHOOTING.md - Database Password Changed](TROUBLESHOOTING.md#problem-database-password-changed)

---

## Technical Reference

### Architecture
- [ARCHITECTURE.md - System Diagram](ARCHITECTURE.md#system-diagram)
- [ARCHITECTURE.md - Network Architecture](ARCHITECTURE.md#network-architecture)
- [ARCHITECTURE.md - Storage Architecture](ARCHITECTURE.md#storage-architecture)

### Metrics
- [ARCHITECTURE.md - Metrics Collection Detail](ARCHITECTURE.md#metrics-collection-detail)
- [CLAUDE.md - Recording Rules](CLAUDE.md#recording-rules-configprometheurecording-rulesyml)

### Alerts
- [README.md - Alerts Explained](README.md#️-alerts-explained)
- [CLAUDE.md - Alert Rules](CLAUDE.md#alert-rules-configprometheusalertsyml)

### Dashboards
- [README.md - Dashboards Explained](README.md#-dashboards-explained-what-each-dashboard-does)
- [CLAUDE.md - Dashboards](CLAUDE.md#dashboards)

---

## Commands Cheat Sheet

```bash
# HEALTH & STATUS
make status          # Are services running?
make metrics         # Are metrics flowing?
make logs           # What's happening?

# START/STOP
make up-all         # Start everything
make down           # Stop everything
make restart        # Restart everything

# TESTING
make test           # Run load test

# DEBUGGING
make logs-grafana      # Grafana logs
make logs-prometheus   # Prometheus logs
make logs-exporter     # Exporter logs

# BACKUP
make export-dashboards  # Save dashboards

# VALIDATION
make check-config    # Check Prometheus config
```

Full command list: [README.md - Quick Reference Card](README.md#-quick-reference-card)

---

## Common Scenarios

### First Day on the Job
```
1. SSH to server: ssh user@217.154.252.167
2. Read QUICKSTART.md (2 min)
3. Check services: make status
4. Open Grafana: http://217.154.252.167:3000
5. Login: admin / SecurePass2024!
6. Browse the 5 dashboards
7. Read README.md (15 min)
8. Complete checklist at bottom of README.md
```

### Daily Routine
```
1. make status
2. Open Grafana PostgreSQL Dashboard
3. Check 4 key metrics (see OPERATIONS-RUNBOOK.md)
4. If all green → done ✅
```

### Got an Alert
```
1. Open OPERATIONS-RUNBOOK.md
2. Find the alert type (Critical/Warning/Info)
3. Follow the procedure
4. Document what you did
```

### Something Broke
```
1. make logs
2. Read TROUBLESHOOTING.md
3. Try suggested fixes
4. If still broken → escalate
```

### Weekly Review
```
1. Monday: Check slow queries (Query Analytics Dashboard)
2. Wednesday: Security review (Security Monitoring Dashboard)
3. Friday: Capacity planning (Server Hardware Dashboard)
```

---

## External Resources

### Access Points
- **Server:** 217.154.252.167 (SSH access required)
- **Grafana:** http://217.154.252.167:3000 (admin/SecurePass2024!)
- **Prometheus:** http://217.154.252.167:9090
- **Metrics:** http://217.154.252.167:9187/metrics
- **cAdvisor:** http://217.154.252.167:8080

### Monitored Database
- **Host:** 217.154.252.167:6432
- **Databases:** postgres, fandom_tracking

### Official Documentation
- Grafana: https://grafana.com/docs/
- Prometheus: https://prometheus.io/docs/
- postgres_exporter: https://github.com/prometheus-community/postgres_exporter

---

## File Structure

```
Monitoring PostgreSQL/
├── INDEX.md                      ← You are here
├── README.md                     ← Start here (main docs)
├── QUICKSTART.md                 ← Quick start guide
├── OPERATIONS-RUNBOOK.md         ← Daily operations
├── TROUBLESHOOTING.md            ← Fix problems
├── ARCHITECTURE.md               ← Technical deep dive
├── CLAUDE.md                     ← Technical reference
│
├── Makefile                      ← All commands
├── docker-compose.yml            ← Service definitions
│
├── config/                       ← Configuration files
│   ├── prometheus/
│   ├── postgres-exporter/
│   └── loki/
│
├── grafana-provisioning/         ← Auto-provisioning
│   ├── datasources/
│   └── dashboards/
│
├── dashboards/                   ← 5 Grafana dashboards
│   ├── postgres-dashboard.json
│   ├── query-analytics-dashboard.json
│   ├── security-monitoring-dashboard.json
│   ├── server-hardware-dashboard.json
│   └── docker-monitoring-dashboard.json
│
└── scripts/                      ← Utility scripts
    ├── load-test.sh
    ├── monitoring-views.sql
    └── enable-query-stats.sql
```

---

## Documentation Maintenance

**Last Updated:** October 2025

**Update Frequency:**
- After major changes to stack
- When new dashboards added
- When procedures change

**Who Updates:**
- DevOps team lead
- After consulting with backend team

**Version Control:**
- All docs in git repository
- Commit changes with clear messages
- Review before merging

---

## Need Help?

1. **First:** Check [TROUBLESHOOTING.md](TROUBLESHOOTING.md)
2. **Second:** Read relevant section in [README.md](README.md)
3. **Still stuck:** Check logs (`make logs`)
4. **Need escalation:** Contact backend team with:
   - What you tried
   - Error messages from logs
   - Screenshots if relevant

---

**Happy Monitoring! 🚀**

*Remember: Most problems are solved by `make restart` and reading the logs.*
