# Variables for Server 1 Infrastructure
# All configurable parameters for the production primary server

# Server Configuration
variable "server_name" {
  description = "Name of the server"
  type        = string
  default     = "production-server-1"
}

variable "server_ip" {
  description = "IP address of Server 1"
  type        = string
  default     = "217.154.252.167"
}

variable "server_specs" {
  description = "Server specifications for reference"
  type        = string
  default     = "4 vCPU, 8GB RAM, Ubuntu 22.04"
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
  default     = "~/.ssh/server1_ed25519.pub"
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key for provisioning"
  type        = string
  default     = "~/.ssh/server1_ed25519"
}

# Docker Configuration
variable "docker_compose_version" {
  description = "Docker Compose version to install"
  type        = string
  default     = "2.23.0"
}

# PostgreSQL Configuration
variable "postgresql_version" {
  description = "PostgreSQL version"
  type        = string
  default     = "14"
}

variable "postgresql_port" {
  description = "PostgreSQL port"
  type        = number
  default     = 5432
}

variable "pgpool_port" {
  description = "pgpool2 port"
  type        = number
  default     = 6432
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
  default     = ["0.0.0.0/0"]
}

# Grafana Configuration
variable "grafana_admin_password" {
  description = "Grafana admin password"
  type        = string
  sensitive   = true
  default     = "SecureGrafana2025!"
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

# Other Server IPs
variable "server2_ip" {
  description = "IP address of Server 2"
  type        = string
  default     = "74.208.113.3"
}

variable "server3_ip" {
  description = "IP address of Server 3"
  type        = string
  default     = "74.208.234.121"
}

# Replication Configuration
variable "replica_user" {
  description = "PostgreSQL replication user"
  type        = string
  default     = "replicator"
}

variable "replica_password" {
  description = "PostgreSQL replication password"
  type        = string
  sensitive   = true
  default     = "ReplicaSecure2025!"
}

# pgBackRest Configuration
variable "pgbackrest_retention_full" {
  description = "Number of full backups to retain"
  type        = number
  default     = 2
}

variable "pgbackrest_retention_diff" {
  description = "Number of differential backups to retain"
  type        = number
  default     = 7
}

# Tags
variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {
    Environment = "production"
    Purpose     = "primary-database"
    ManagedBy   = "terraform"
    Server      = "server-1"
  }
}