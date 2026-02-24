# ⚡ Quick Start - 2 Minutes to Monitoring

## Start the Stack
```bash
make up-all
```
Wait 15 seconds. Done.

## Open Grafana
**URL:** http://217.154.252.167:3000

**Login:**
- Username: `admin`
- Password: `SecurePass2024!`

## What You'll See

**5 Dashboards:**

1. **PostgreSQL Dashboard** → Daily health check (connections, performance)
2. **Query Analytics** → Find slow queries
3. **Security Monitoring** → Check who's accessing
4. **Server Hardware** → CPU, RAM, Disk
5. **Docker Monitoring** → Container health

## Essential Commands

| Task | Command |
|------|---------|
| Check status | `make status` |
| View logs | `make logs` |
| Restart | `make restart` |
| Stop | `make down` |

## What's Being Monitored?

**Database Server:** 217.154.252.167:6432

**Databases:**
- `postgres`
- `fandom_tracking`

**Every 15 seconds:**
- Connections count
- Query speed
- Cache performance
- Disk usage
- Active transactions

## Test It Works

```bash
make test
```
Choose option **2** (Connection Spike), then watch the "Active Connections" graph in Grafana spike up.

If you see the spike → monitoring works! ✅

## Need More Info?

Read full documentation: `README.md`

---

**That's it!** You're monitoring PostgreSQL. 🎉
