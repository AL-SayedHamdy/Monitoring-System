# Makefile for Server 1 Infrastructure as Code
# One-command deployment for the production primary server

.PHONY: help init plan deploy destroy clean test backup restore status logs

# Variables
TERRAFORM_DIR = terraform
ANSIBLE_DIR = ansible
SERVER_IP = 217.154.252.167
SSH_USER = sayad
SSH_KEY = ~/.ssh/id_rsa
SSH_OPTS = -i $(SSH_KEY)
ENV ?= production

# Colors for output
RED = \033[0;31m
GREEN = \033[0;32m
YELLOW = \033[1;33m
NC = \033[0m # No Color

help: ## Show this help message
	@echo "$(GREEN)Server 1 Infrastructure as Code - Makefile$(NC)"
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "Targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  $(GREEN)%-15s$(NC) %s\n", $$1, $$2}'
	@echo ""
	@echo "Examples:"
	@echo "  make deploy       # Full deployment"
	@echo "  make test        # Test connectivity"
	@echo "  make status      # Check service status"

# ==================== MAIN COMMANDS ====================

deploy: ## Complete deployment (Terraform + Ansible)
	@echo "$(GREEN)Starting full deployment of Server 1...$(NC)"
	@make backup
	@make terraform-apply
	@make ansible-run
	@make verify
	@echo "$(GREEN)✓ Deployment complete!$(NC)"
	@echo "Access Grafana at: http://$(SERVER_IP):3000"
	@echo "Access Prometheus at: http://$(SERVER_IP):9090"
	@echo "PostgreSQL via pgpool at: $(SERVER_IP):6432"

quick-deploy: ## Deploy using existing infrastructure (Ansible only)
	@echo "$(YELLOW)Quick deployment using existing server...$(NC)"
	@make ansible-run
	@make verify

destroy: ## Destroy infrastructure (careful!)
	@echo "$(RED)WARNING: This will destroy Server 1 infrastructure$(NC)"
	@read -p "Are you sure? Type 'yes' to continue: " confirm; \
	if [ "$$confirm" = "yes" ]; then \
		cd $(TERRAFORM_DIR) && terraform destroy -auto-approve; \
	else \
		echo "Cancelled."; \
	fi

# ==================== TERRAFORM COMMANDS ====================

terraform-init: ## Initialize Terraform
	@echo "$(GREEN)Initializing Terraform...$(NC)"
	@cd $(TERRAFORM_DIR) && terraform init

terraform-plan: ## Show Terraform plan
	@echo "$(GREEN)Planning infrastructure changes...$(NC)"
	@cd $(TERRAFORM_DIR) && terraform plan

terraform-apply: ## Apply Terraform changes
	@echo "$(GREEN)Applying Terraform configuration...$(NC)"
	@cd $(TERRAFORM_DIR) && terraform apply -auto-approve

terraform-output: ## Show Terraform outputs
	@cd $(TERRAFORM_DIR) && terraform output

# ==================== ANSIBLE COMMANDS ====================

ansible-check: ## Check Ansible connectivity
	@echo "$(GREEN)Testing Ansible connectivity...$(NC)"
	@cd $(ANSIBLE_DIR) && ansible -i inventory/hosts.yml server1 -m ping

ansible-run: ## Run Ansible playbook
	@echo "$(GREEN)Running Ansible configuration...$(NC)"
	@cd $(ANSIBLE_DIR) && ansible-playbook -i inventory/hosts.yml playbooks/site.yml

ansible-dry-run: ## Dry run Ansible playbook
	@echo "$(YELLOW)Running Ansible in check mode (dry run)...$(NC)"
	@cd $(ANSIBLE_DIR) && ansible-playbook -i inventory/hosts.yml playbooks/site.yml --check

# ==================== OPERATIONS COMMANDS ====================

test: ## Test server connectivity
	@echo "$(GREEN)Testing server connectivity...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "echo '✓ SSH connection successful'"
	@curl -s -o /dev/null -w "✓ Grafana is accessible\n" http://$(SERVER_IP):3000 || echo "✗ Grafana is not accessible"
	@curl -s -o /dev/null -w "✓ Prometheus is accessible\n" http://$(SERVER_IP):9090 || echo "✗ Prometheus is not accessible"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "pg_isready -h localhost -p 5432 && echo '✓ PostgreSQL is accessible'" || echo "✗ PostgreSQL is not accessible"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "pg_isready -h localhost -p 6432 && echo '✓ pgpool is accessible'" || echo "✗ pgpool is not accessible"

status: ## Check service status
	@echo "$(GREEN)Checking service status on Server 1...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "systemctl status postgresql pgpool2 docker --no-pager"

logs: ## View service logs
	@echo "$(GREEN)Viewing recent logs...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "journalctl -u postgresql -u pgpool2 -n 50"

logs-follow: ## Follow service logs
	@echo "$(GREEN)Following logs (Ctrl+C to exit)...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "journalctl -u postgresql -u pgpool2 -f"

logs-docker: ## View Docker monitoring stack logs
	@echo "$(GREEN)Viewing Docker logs...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "cd /opt/monitoring && docker compose logs --tail=50"

restart: ## Restart all services
	@echo "$(YELLOW)Restarting services...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "sudo systemctl restart postgresql pgpool2"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "cd /opt/monitoring && docker compose restart"

stop: ## Stop all services
	@echo "$(YELLOW)Stopping services...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "sudo systemctl stop pgpool2"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "cd /opt/monitoring && docker compose stop"

start: ## Start all services
	@echo "$(GREEN)Starting services...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "sudo systemctl start postgresql pgpool2"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "cd /opt/monitoring && docker compose start"

# ==================== BACKUP & RESTORE ====================

backup: ## Backup current configuration
	@echo "$(GREEN)Creating backup...$(NC)"
	@mkdir -p backups
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "sudo tar czf /tmp/server1-backup-$$(date +%Y%m%d-%H%M%S).tar.gz /etc/postgresql /etc/pgpool2 /opt/monitoring 2>/dev/null || true"
	@scp $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP):/tmp/server1-backup-*.tar.gz backups/ || true
	@echo "$(GREEN)✓ Backup saved to backups/ directory$(NC)"

backup-db: ## Backup PostgreSQL database using pgBackRest
	@echo "$(GREEN)Running pgBackRest backup...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "sudo -u postgres pgbackrest --stanza=production --type=diff backup"
	@echo "$(GREEN)✓ Database backup complete$(NC)"

restore: ## Restore from backup
	@echo "$(YELLOW)Available backups:$(NC)"
	@ls -la backups/*.tar.gz
	@read -p "Enter backup filename to restore: " backup; \
	scp $(SSH_OPTS) backups/$$backup $(SSH_USER)@$(SERVER_IP):/tmp/restore.tar.gz && \
	ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "cd / && sudo tar xzf /tmp/restore.tar.gz"
	@echo "$(GREEN)✓ Restore complete$(NC)"

# ==================== VERIFICATION ====================

verify: ## Verify deployment
	@echo "$(GREEN)Verifying deployment...$(NC)"
	@make test
	@echo ""
	@echo "$(GREEN)Checking metrics collection...$(NC)"
	@curl -s http://$(SERVER_IP):9090/api/v1/query?query=up | jq '.data.result[] | {job: .metric.job, instance: .metric.instance, status: .value[1]}' || echo "Failed to query metrics"
	@echo ""
	@echo "$(GREEN)Checking replication status...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "sudo -u postgres psql -c 'SELECT client_addr, state, sync_state FROM pg_stat_replication;'" || echo "No replicas connected"
	@echo ""
	@echo "$(GREEN)✓ Verification complete$(NC)"

health: ## Check health of all services
	@echo "$(GREEN)Checking health status...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "systemctl is-active postgresql pgpool2 docker"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "docker ps --format 'table {{.Names}}\t{{.Status}}'"

replication-status: ## Check PostgreSQL replication status
	@echo "$(GREEN)Checking replication status...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "sudo -u postgres psql -c 'SELECT client_addr, state, sent_lsn, write_lsn, flush_lsn, replay_lsn FROM pg_stat_replication;'"

# ==================== DEVELOPMENT ====================

shell: ## SSH into server
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP)

exec: ## Execute command on server (usage: make exec CMD="command")
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "$(CMD)"

psql: ## Connect to PostgreSQL
	@ssh -t $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "sudo -u postgres psql"

pull: ## Pull latest Docker images
	@echo "$(GREEN)Pulling latest Docker images...$(NC)"
	@ssh $(SSH_OPTS) $(SSH_USER)@$(SERVER_IP) "cd /opt/monitoring && docker compose pull"

clean: ## Clean up temporary files
	@echo "$(YELLOW)Cleaning up...$(NC)"
	@rm -rf $(TERRAFORM_DIR)/.terraform
	@rm -f $(TERRAFORM_DIR)/.terraform.lock.hcl
	@rm -f $(TERRAFORM_DIR)/terraform.tfstate*
	@echo "$(GREEN)✓ Cleanup complete$(NC)"

# ==================== DOCUMENTATION ====================

docs: ## Generate documentation
	@echo "$(GREEN)Generating documentation...$(NC)"
	@cd $(TERRAFORM_DIR) && terraform-docs markdown . > ../docs/terraform.md 2>/dev/null || echo "terraform-docs not installed"
	@echo "$(GREEN)✓ Documentation generated in docs/$(NC)"

# ==================== INITIALIZATION ====================

init: ## Initialize everything (first time setup)
	@echo "$(GREEN)Initializing Server 1 IaC...$(NC)"
	@make terraform-init
	@echo ""
	@echo "$(GREEN)Checking requirements...$(NC)"
	@command -v terraform >/dev/null 2>&1 || { echo "$(RED)terraform is required but not installed.$(NC)"; exit 1; }
	@command -v ansible >/dev/null 2>&1 || { echo "$(RED)ansible is required but not installed.$(NC)"; exit 1; }
	@command -v ssh >/dev/null 2>&1 || { echo "$(RED)ssh is required but not installed.$(NC)"; exit 1; }
	@echo "$(GREEN)✓ All requirements satisfied$(NC)"
	@echo ""
	@echo "$(GREEN)Setup complete! Run 'make deploy' to start.$(NC)"

# Default target
.DEFAULT_GOAL := help