# Main Terraform Configuration for Server 1 (Production Primary)
# This configures an existing VPS server

# ========================================
# Verify Server Connectivity
# ========================================
resource "null_resource" "server1_existing" {
  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  provisioner "remote-exec" {
    inline = [
      "echo 'Server 1 is reachable'",
      "uname -a",
      "lsb_release -a"
    ]
  }
}

# ========================================
# Configure Firewall Rules
# ========================================
resource "null_resource" "firewall_rules" {
  depends_on = [null_resource.server1_existing]

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  provisioner "remote-exec" {
    inline = [
      "sudo apt-get update",
      "sudo apt-get install -y ufw",
      "sudo ufw --force enable",
      "sudo ufw default deny incoming",
      "sudo ufw default allow outgoing",

      # Allow SSH
      "sudo ufw allow 22/tcp",

      # Allow PostgreSQL
      "sudo ufw allow ${var.postgresql_port}/tcp",
      "sudo ufw allow ${var.pgpool_port}/tcp",

      # Allow Grafana
      "sudo ufw allow 3000/tcp",

      # Allow Prometheus
      "sudo ufw allow 9090/tcp",

      # Allow exporters
      "sudo ufw allow 9100/tcp",
      "sudo ufw allow 9187/tcp",
      "sudo ufw allow 8080/tcp",
      "sudo ufw allow 3100/tcp",

      "sudo ufw reload",
      "sudo ufw status verbose"
    ]
  }
}

# ========================================
# Install Docker
# ========================================
resource "null_resource" "install_docker" {
  depends_on = [null_resource.firewall_rules]

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  provisioner "remote-exec" {
    script = "../scripts/install_docker.sh"
  }
}

# ========================================
# Create Directory Structure
# ========================================
resource "null_resource" "create_directories" {
  depends_on = [null_resource.install_docker]

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  provisioner "remote-exec" {
    inline = [
      "sudo mkdir -p /opt/monitoring/{config,data,logs,backups}",
      "sudo mkdir -p /opt/monitoring/config/{prometheus,grafana,loki}",
      "sudo mkdir -p /opt/monitoring/data/{prometheus,grafana,loki}",
      "sudo mkdir -p /opt/monitoring/grafana-provisioning/{dashboards,datasources}",
      "sudo chown -R ${var.ssh_user}:${var.ssh_user} /opt/monitoring",
      "sudo chmod -R 755 /opt/monitoring"
    ]
  }
}

# ========================================
# Outputs
# ========================================
output "server_ip" {
  value       = var.server_ip
  description = "IP address of Server 1"
}

output "grafana_url" {
  value       = "http://${var.server_ip}:3000"
  description = "Grafana URL"
}

output "prometheus_url" {
  value       = "http://${var.server_ip}:9090"
  description = "Prometheus URL"
}

output "postgresql_connection" {
  value       = "${var.server_ip}:${var.postgresql_port}"
  description = "PostgreSQL connection"
}

output "pgpool_connection" {
  value       = "${var.server_ip}:${var.pgpool_port}"
  description = "pgpool2 connection"
}

output "ssh_command" {
  value       = "ssh ${var.ssh_user}@${var.server_ip}"
  description = "SSH connection command"
}