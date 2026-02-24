#!/bin/bash

###############################################################################
# Grafana Dashboard Deployment Script
#
# This script deploys the new professional Grafana dashboards by:
# 1. Backing up existing dashboards
# 2. Removing old dashboards (except PostgreSQL dashboard)
# 3. Copying new dashboards to Grafana provisioning directory
# 4. Restarting Grafana to load new dashboards
#
# Usage: sudo ./deploy-new-dashboards.sh
###############################################################################

set -e  # Exit on any error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
GRAFANA_PROVISIONING_DIR="/etc/grafana/provisioning/dashboards"
BACKUP_DIR="/root/grafana-dashboard-backup-$(date +%Y%m%d-%H%M%S)"
REPO_DASHBOARD_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/dashboards"

# Check if running as root
if [ "$EUID" -ne 0 ]; then
   echo -e "${RED}Error: This script must be run as root (use sudo)${NC}"
   exit 1
fi

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Grafana Dashboard Deployment${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Step 1: Backup existing dashboards
echo -e "${YELLOW}[1/5] Backing up existing dashboards...${NC}"
mkdir -p "$BACKUP_DIR"
if [ -d "$GRAFANA_PROVISIONING_DIR" ]; then
    cp -r "$GRAFANA_PROVISIONING_DIR"/* "$BACKUP_DIR/" 2>/dev/null || true
    echo -e "${GREEN}Backup created at: $BACKUP_DIR${NC}"
else
    echo -e "${YELLOW}Warning: Grafana provisioning directory not found${NC}"
fi
echo ""

# Step 2: List dashboards to be removed
echo -e "${YELLOW}[2/5] Identifying old dashboards to remove...${NC}"
DASHBOARDS_TO_REMOVE=(
    "security-monitoring-dashboard.json"
    "unified-infrastructure-dashboard.json"
    "infrastructure-ha-dashboard.json"
    "clean-servers-monitoring.json"
    "load-balancer-dashboard.json"
    "all-servers-monitoring-v2.json"
)

for dashboard in "${DASHBOARDS_TO_REMOVE[@]}"; do
    if [ -f "$GRAFANA_PROVISIONING_DIR/$dashboard" ]; then
        echo -e "  - Will remove: ${RED}$dashboard${NC}"
    fi
done
echo ""

# Step 3: Remove old dashboards
echo -e "${YELLOW}[3/5] Removing old dashboards...${NC}"
for dashboard in "${DASHBOARDS_TO_REMOVE[@]}"; do
    if [ -f "$GRAFANA_PROVISIONING_DIR/$dashboard" ]; then
        rm -f "$GRAFANA_PROVISIONING_DIR/$dashboard"
        echo -e "  ${GREEN}Removed: $dashboard${NC}"
    fi
done
echo ""

# Step 4: Copy new dashboards
echo -e "${YELLOW}[4/5] Deploying new dashboards...${NC}"
NEW_DASHBOARDS=(
    "server-health-detailed-view.json"
    "infrastructure-overview-multi-server.json"
)

for dashboard in "${NEW_DASHBOARDS[@]}"; do
    if [ -f "$REPO_DASHBOARD_DIR/$dashboard" ]; then
        cp "$REPO_DASHBOARD_DIR/$dashboard" "$GRAFANA_PROVISIONING_DIR/"
        echo -e "  ${GREEN}Deployed: $dashboard${NC}"
    else
        echo -e "  ${RED}Error: $dashboard not found in $REPO_DASHBOARD_DIR${NC}"
        exit 1
    fi
done

# Set proper permissions
chown -R grafana:grafana "$GRAFANA_PROVISIONING_DIR"
chmod 644 "$GRAFANA_PROVISIONING_DIR"/*.json
echo ""

# Step 5: Restart Grafana
echo -e "${YELLOW}[5/5] Restarting Grafana...${NC}"
systemctl restart grafana-server

# Wait for Grafana to start
echo -e "${BLUE}Waiting for Grafana to start...${NC}"
sleep 5

if systemctl is-active --quiet grafana-server; then
    echo -e "${GREEN}Grafana restarted successfully!${NC}"
else
    echo -e "${RED}Error: Grafana failed to start. Check logs with: journalctl -u grafana-server -n 50${NC}"
    exit 1
fi

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}Deployment Complete!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${GREEN}New dashboards deployed:${NC}"
echo -e "  1. Server Health - Detailed View"
echo -e "  2. Infrastructure Overview - Multi-Server"
echo ""
echo -e "${GREEN}Kept existing dashboard:${NC}"
echo -e "  - PostgreSQL Monitoring Dashboard"
echo ""
echo -e "${YELLOW}Backup location:${NC} $BACKUP_DIR"
echo ""
echo -e "${BLUE}Next steps:${NC}"
echo -e "  1. Access Grafana at: http://74.208.234.121:3000"
echo -e "  2. Verify new dashboards are loaded"
echo -e "  3. For Server 3 monitoring, ensure node_exporter is installed on Server 3"
echo ""
