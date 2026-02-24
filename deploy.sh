#!/bin/bash

# PostgreSQL Monitoring Stack Deployment Script
# Server: 217.154.252.167

set -e

echo "🚀 PostgreSQL Monitoring Stack Deployment"
echo "========================================="
echo ""

# Check if Docker and Docker Compose are installed
if ! command -v docker &> /dev/null; then
    echo "❌ Docker is not installed. Please install Docker first."
    exit 1
fi

if ! docker compose version &> /dev/null && ! docker-compose version &> /dev/null; then
    echo "❌ Docker Compose is not installed. Please install Docker Compose first."
    exit 1
fi

# Create necessary directories if they don't exist
echo "📁 Creating necessary directories..."
mkdir -p config/postgres-exporter
mkdir -p config/prometheus
mkdir -p config/loki
mkdir -p grafana-provisioning/datasources
mkdir -p grafana-provisioning/dashboards
mkdir -p dashboards

# Check if .env file exists
if [ ! -f .env ]; then
    echo "⚠️  .env file not found. Creating from defaults..."
    cat > .env << 'EOF'
# PostgreSQL Connection (localhost since DB is on same server)
POSTGRES_HOST=host.docker.internal
POSTGRES_PORT=6432
POSTGRES_DB=postgres
POSTGRES_USER=postgres
POSTGRES_PASSWORD=Fandom123@

# Grafana Admin - CHANGE THIS!
GRAFANA_USER=admin
GRAFANA_PASSWORD=SecurePass2024!
EOF
    echo "✅ .env file created. Please review and update passwords if needed."
fi

# Stop any existing containers
echo ""
echo "🛑 Stopping existing containers (if any)..."
docker compose down 2>/dev/null || true

# Pull latest images
echo ""
echo "📦 Pulling latest Docker images..."
docker compose pull

# Start the stack
echo ""
echo "🚀 Starting monitoring stack..."
docker compose up -d

# Wait for services to be healthy
echo ""
echo "⏳ Waiting for services to be healthy..."
sleep 10

# Check service status
echo ""
echo "📊 Service Status:"
docker compose ps

# Display access information
echo ""
echo "========================================="
echo "✅ Deployment Complete!"
echo "========================================="
echo ""
echo "📌 Access Points:"
echo "  • Grafana:    http://217.154.252.167:3000"
echo "              Username: admin"
echo "              Password: SecurePass2024! (or check .env file)"
echo ""
echo "  • Prometheus: http://217.154.252.167:9090 (internal)"
echo "  • Exporter:   http://217.154.252.167:9187/metrics (internal)"
echo ""
echo "📝 Useful Commands:"
echo "  • View logs:        docker compose logs -f"
echo "  • Stop stack:       docker compose down"
echo "  • Restart stack:    docker compose restart"
echo "  • Check status:     docker compose ps"
echo ""
echo "🔒 Security Note:"
echo "  Please change the default Grafana password after first login!"
echo ""