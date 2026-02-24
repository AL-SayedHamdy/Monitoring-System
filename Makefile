# PostgreSQL Monitoring Stack Makefile
# Simple commands for managing the monitoring stack

.PHONY: help up down restart status logs clean test

# Default target
help:
	@echo "PostgreSQL Monitoring Stack Commands:"
	@echo ""
	@echo "  make up        - Start all core monitoring services"
	@echo "  make up-all    - Start all services including optional ones"
	@echo "  make down      - Stop all services"
	@echo "  make restart   - Restart all services"
	@echo "  make status    - Show service status"
	@echo "  make logs      - Show service logs"
	@echo "  make clean     - Remove all containers and volumes"
	@echo "  make test      - Run load tests"
	@echo "  make setup     - Initial setup (create directories, copy env)"
	@echo ""
	@echo "Service-specific commands:"
	@echo "  make logs-prometheus  - Show Prometheus logs"
	@echo "  make logs-grafana    - Show Grafana logs"
	@echo "  make logs-exporter   - Show postgres_exporter logs"

# Setup environment
setup:
	@echo "Setting up monitoring environment..."
	@mkdir -p config/{prometheus,grafana,loki,alertmanager,blackbox}
	@mkdir -p scripts tests docs dashboards grafana-provisioning
	@[ -f .env ] || cp .env.example .env
	@echo "Setup complete! Edit .env file with your settings."

# Start core services
up:
	@echo "Starting core monitoring services..."
	@docker compose up -d postgres_exporter prometheus grafana
	@echo "Services started! Access Grafana at http://217.154.252.167:3000"

# Start all services
up-all:
	@echo "Starting all monitoring services..."
	@docker compose up -d
	@echo "All services started!"

# Stop all services
down:
	@echo "Stopping all services..."
	@docker compose down
	@echo "Services stopped."

# Restart services
restart: down up

# Show service status
status:
	@docker compose ps

# Show logs for all services
logs:
	@docker compose logs -f --tail=100

# Service-specific logs
logs-prometheus:
	@docker compose logs -f prometheus --tail=100

logs-grafana:
	@docker compose logs -f grafana --tail=100

logs-exporter:
	@docker compose logs -f postgres_exporter --tail=100

# Clean everything (including volumes)
clean:
	@echo "WARNING: This will remove all containers and data!"
	@echo "Press Ctrl+C to cancel, or wait 5 seconds..."
	@sleep 5
	@docker compose down -v
	@echo "Cleanup complete."

# Run load tests
test:
	@echo "Running load tests..."
	@bash scripts/load-test.sh

# Check configuration
check-config:
	@echo "Checking Prometheus configuration..."
	@docker run --rm -v $(PWD)/config/prometheus:/prometheus-config prom/prometheus promtool check config /prometheus-config/prometheus.yml
	@echo "Configuration valid!"

# Export Grafana dashboards
export-dashboards:
	@echo "Exporting Grafana dashboards..."
	@mkdir -p dashboards/export
	@curl -s http://admin:admin@localhost:3000/api/dashboards/db/postgres-monitoring | jq '.dashboard' > dashboards/export/postgres-monitoring.json
	@echo "Dashboards exported to dashboards/export/"

# Import Grafana dashboards
import-dashboards:
	@echo "Importing Grafana dashboards..."
	@curl -X POST http://admin:admin@localhost:3000/api/dashboards/db \
		-H "Content-Type: application/json" \
		-d @dashboards/postgres-dashboard.json
	@echo "Dashboards imported!"

# Show metrics
metrics:
	@echo "PostgreSQL Exporter metrics:"
	@curl -s http://localhost:9187/metrics | grep -E "^pg_" | head -20
	@echo ""
	@echo "Prometheus targets:"
	@curl -s http://localhost:9090/api/v1/targets | jq '.data.activeTargets[] | {job:.labels.job, instance:.labels.instance, health:.health}'