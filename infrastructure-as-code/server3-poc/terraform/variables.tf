# Variables for Server 3 Infrastructure
# All configurable parameters for our infrastructure

# Server Configuration
variable "server_name" {
  description = "Name of the server"
  type        = string
  default     = "loadbalancer-server-3"
}

variable "server_ip" {
  description = "IP address of Server 3"
  type        = string
  default     = "74.208.234.121"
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
  default     = "~/.ssh/id_rsa.pub"
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key for provisioning"
  type        = string
  default     = "~/.ssh/id_rsa"
}

# Security Configuration
variable "allowed_ssh_ips" {
  description = "IP addresses allowed to SSH"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # Change this to your IP!
}

# HAProxy Configuration
variable "haproxy_stats_password" {
  description = "HAProxy statistics dashboard password"
  type        = string
  sensitive   = true
  default     = "HaproxyStats2025!"
}

# Server 1 Configuration (Primary backend)
variable "server1_ip" {
  description = "IP address of Server 1 (Primary Grafana)"
  type        = string
  default     = "217.154.252.167"
}

variable "server1_grafana_port" {
  description = "Grafana port on Server 1"
  type        = string
  default     = "3000"
}

# Server 2 Configuration (Backup backend)
variable "server2_ip" {
  description = "IP address of Server 2 (Backup Grafana)"
  type        = string
  default     = "74.208.113.3"
}

variable "server2_grafana_port" {
  description = "Grafana port on Server 2"
  type        = string
  default     = "3000"
}

# Load Balancer Configuration
variable "lb_algorithm" {
  description = "Load balancing algorithm (roundrobin, leastconn, source)"
  type        = string
  default     = "roundrobin"
}

variable "health_check_interval" {
  description = "Health check interval in milliseconds"
  type        = string
  default     = "5000"
}

# DNS Configuration
variable "dns_domain" {
  description = "Local DNS domain name"
  type        = string
  default     = "monitoring.local"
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

# Tags
variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {
    Environment = "production"
    Purpose     = "load-balancer"
    ManagedBy   = "terraform"
    Server      = "server-3"
  }
}
