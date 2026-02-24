# Variables for Server 2 Infrastructure
# All configurable parameters for our infrastructure

# Server Configuration
variable "server_name" {
  description = "Name of the server"
  type        = string
  default     = "monitoring-server-2"
}

variable "server_ip" {
  description = "IP address of Server 2"
  type        = string
  default     = "74.208.113.3"
}

# VPS server specifications (for documentation only - server already exists)
variable "server_specs" {
  description = "Server specifications for reference"
  type        = string
  default     = "2-4 vCPU, 4-8GB RAM, Ubuntu 22.04"
}

# SSH Configuration
variable "ssh_user" {
  description = "SSH username for the server"
  type        = string
  default     = "root"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key"
  type        = string
  default     = "~/.ssh/server2_ed25519.pub"
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key for provisioning"
  type        = string
  default     = "~/.ssh/server2_ed25519"
}

# Docker Configuration
variable "docker_compose_version" {
  description = "Docker Compose version to install"
  type        = string
  default     = "2.23.0"
}

# Monitoring Stack Versions
variable "grafana_version" {
  description = "Grafana Docker image version"
  type        = string
  default     = "latest"
}

variable "prometheus_version" {
  description = "Prometheus Docker image version"
  type        = string
  default     = "latest"
}

variable "loki_version" {
  description = "Loki Docker image version"
  type        = string
  default     = "latest"
}

variable "node_exporter_version" {
  description = "Node Exporter version"
  type        = string
  default     = "latest"
}

variable "cadvisor_version" {
  description = "cAdvisor version"
  type        = string
  default     = "v0.47.0"
}

# Security Configuration
variable "allowed_ssh_ips" {
  description = "IP addresses allowed to SSH"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # Change this to your IP!
}

variable "allowed_grafana_ips" {
  description = "IP addresses allowed to access Grafana"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # Change this to restrict access
}

# Grafana Configuration
variable "grafana_admin_password" {
  description = "Grafana admin password"
  type        = string
  sensitive   = true
  default     = "SecurePass2024!"
}

# Prometheus Configuration
variable "prometheus_retention_days" {
  description = "How many days to retain Prometheus data"
  type        = number
  default     = 30
}

variable "prometheus_scrape_interval" {
  description = "How often Prometheus scrapes metrics"
  type        = string
  default     = "15s"
}

# Server 1 Configuration (for monitoring)
variable "server1_ip" {
  description = "IP address of Server 1 (to monitor)"
  type        = string
  default     = "217.154.252.167"
}

variable "server1_postgres_port" {
  description = "PostgreSQL port on Server 1"
  type        = string
  default     = "6432"
}

# Database Configuration for postgres_exporter
variable "postgres_connection_string" {
  description = "PostgreSQL connection string for monitoring"
  type        = string
  sensitive   = true
  default     = "postgresql://postgres:Fandom123%40@217.154.252.167:6432/postgres?sslmode=disable"
}

# Backup Configuration
variable "enable_automated_backups" {
  description = "Enable automated backups"
  type        = bool
  default     = true
}

variable "backup_retention_days" {
  description = "Days to retain backups"
  type        = number
  default     = 7
}

# Alerting Configuration
variable "alert_email" {
  description = "Email for alerts"
  type        = string
  default     = ""
}

variable "discord_webhook_url" {
  description = "Discord webhook for alerts"
  type        = string
  sensitive   = true
  default     = ""
}

# Tags
variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {
    Environment = "production"
    Purpose     = "monitoring"
    ManagedBy   = "terraform"
    Server      = "server-2"
  }
}