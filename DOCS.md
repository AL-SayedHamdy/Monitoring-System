# PostgreSQL Monitoring Stack - Documentation

## What is this?

Monitoring system that monitors our PostgreSQL database at **217.154.252.167:6432**

Tracks database performance, queries, connections, and server health in real-time using Grafana dashboards.

---

## Dashboards (5 total)

1. **PostgreSQL Monitoring Dashboard** - General database health, connections, transactions, cache performance
2. **PostgreSQL Query Analytics** - Query performance, slow queries, execution times
3. **PostgreSQL Security Monitoring** - Login attempts, access patterns, security events
4. **Server Hardware Monitoring** - CPU, RAM, disk space (requires node_exporter)
5. **cAdvisor Docker Insights** - Docker container metrics and resource usage

---

## How to Run

**Start everything:**
```bash
docker compose up -d
```

**Stop everything:**
```bash
docker compose down
```

**Restart:**
```bash
docker compose restart
```

**Check status:**
```bash
docker compose ps
```

**View logs:**
```bash
docker compose logs -f
```

---

## Access Points

- **Grafana (main interface):** http://217.154.252.167:3000
  - Username: `admin`
  - Password: `SecurePass2024!`

- **Prometheus:** http://217.154.252.167:9090
- **Metrics endpoint:** http://217.154.252.167:9187/metrics
- **cAdvisor:** http://217.154.252.167:8080

---

## Stack Used

- **Grafana** - Dashboard visualization
- **Prometheus** - Metrics storage (30 days retention)
- **postgres_exporter** - Collects PostgreSQL metrics
- **Loki + Promtail** - Log aggregation
- **cAdvisor** - Docker container monitoring

---

## Database Info

- **Server:** 217.154.252.167:6432
- **Databases monitored:** postgres, fandom_tracking
- **Metrics collected:** Every 15 seconds
- **User:** postgres
- **Password:** Fandom123@

---

## Optional: Using Make Commands

If on Linux server (make available):

```bash
make up-all      # Start all services
make down        # Stop services
make status      # Check status
make logs        # View logs
make restart     # Restart everything
```

---

## Configuration Files

- `docker-compose.yml` - Service definitions
- `config/prometheus/prometheus.yml` - Scrape configs
- `config/prometheus/alerts.yml` - Alert rules
- `config/postgres-exporter/queries.yaml` - Custom queries
- `dashboards/` - Grafana dashboard JSON files

---

## Troubleshooting

**Can't access Grafana?**
- Check Docker is running: `docker compose ps`
- Check firewall allows port 3000

**No data in dashboards?**
- Check postgres_exporter is running
- Check database is reachable at 217.154.252.167:6432
- View logs: `docker compose logs postgres_exporter`

**Service keeps restarting?**
- Check logs: `docker compose logs [service-name]`
- Usually a database connection issue

---

## Important Notes

- Change default Grafana password after first login
- Alert rules are in `config/prometheus/alerts.yml` (critical/warning/info levels)
- Data is stored in Docker volumes (persists across restarts)
- To delete all data: `docker compose down -v` (warning: deletes everything!)

---

**If you have question just ask me @Fhranz or just ask claude XD**
