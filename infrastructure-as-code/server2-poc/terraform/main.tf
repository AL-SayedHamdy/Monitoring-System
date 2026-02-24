# Main Terraform Configuration for Server 2 (VPS)
# This configures an existing VPS server

# ========================================
# Verify Server Connectivity
# ========================================
resource "null_resource" "server2_existing" {
  # This represents your existing VPS at 74.208.113.3

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  # Ensure server is reachable
  provisioner "remote-exec" {
    inline = [
      "echo 'Server 2 is reachable'",
      "uname -a",
      "lsb_release -a"
    ]
  }
}

# ========================================
# Configure Firewall Rules
# ========================================
resource "null_resource" "firewall_rules" {
  depends_on = [null_resource.server2_existing]

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  provisioner "remote-exec" {
    inline = [
      # Install UFW if not present
      "sudo apt-get update",
      "sudo apt-get install -y ufw",

      # Configure firewall rules
      "sudo ufw --force enable",
      "sudo ufw default deny incoming",
      "sudo ufw default allow outgoing",

      # Allow SSH (restricted to specific IPs if configured)
      join("", [for ip in var.allowed_ssh_ips : "sudo ufw allow from ${ip} to any port 22 && "]),

      # Allow Grafana
      "sudo ufw allow 3000/tcp",

      # Allow Prometheus
      "sudo ufw allow 9090/tcp",

      # Allow exporters
      "sudo ufw allow 9100/tcp",  # node_exporter
      "sudo ufw allow 9187/tcp",  # postgres_exporter
      "sudo ufw allow 8080/tcp",  # cAdvisor
      "sudo ufw allow 3100/tcp",  # Loki

      # Reload UFW
      "sudo ufw reload",
      "sudo ufw status verbose"
    ]
  }
}

# ========================================
# Install Docker and Docker Compose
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
      # Create monitoring directory structure
      "sudo mkdir -p /opt/monitoring/{config,data,logs,backups}",
      "sudo mkdir -p /opt/monitoring/config/{prometheus,grafana,loki,alertmanager}",
      "sudo mkdir -p /opt/monitoring/data/{prometheus,grafana,loki}",
      "sudo mkdir -p /opt/monitoring/grafana-provisioning/{dashboards,datasources}",

      # Set permissions
      "sudo chown -R ${var.ssh_user}:${var.ssh_user} /opt/monitoring",
      "sudo chmod -R 755 /opt/monitoring"
    ]
  }
}

# ========================================
# Upload Configuration Files
# ========================================
resource "null_resource" "upload_configs" {
  depends_on = [null_resource.create_directories]

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  # Upload docker-compose.yml
  provisioner "file" {
    content = templatefile("../ansible/templates/docker-compose.yml.tpl", {
      grafana_version        = var.grafana_version
      prometheus_version     = var.prometheus_version
      loki_version          = var.loki_version
      node_exporter_version = var.node_exporter_version
      cadvisor_version      = var.cadvisor_version
      grafana_admin_password = var.grafana_admin_password
      postgres_connection_string = var.postgres_connection_string
    })
    destination = "/opt/monitoring/docker-compose.yml"
  }

  # Upload Prometheus config
  provisioner "file" {
    content = templatefile("../ansible/templates/prometheus.yml.tpl", {
      scrape_interval = var.prometheus_scrape_interval
      server1_ip      = var.server1_ip
      server2_ip      = var.server_ip
    })
    destination = "/opt/monitoring/config/prometheus/prometheus.yml"
  }
}

# ========================================
# Start Monitoring Stack
# ========================================
resource "null_resource" "start_monitoring" {
  depends_on = [null_resource.upload_configs]

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  provisioner "remote-exec" {
    inline = [
      "cd /opt/monitoring",
      "docker-compose pull",
      "docker-compose up -d",
      "sleep 10",
      "docker-compose ps"
    ]
  }
}

# ========================================
# Outputs
# ========================================
output "server_ip" {
  value = var.server_ip
  description = "IP address of Server 2"
}

output "grafana_url" {
  value = "http://${var.server_ip}:3000"
  description = "Grafana URL"
}

output "prometheus_url" {
  value = "http://${var.server_ip}:9090"
  description = "Prometheus URL"
}

output "ssh_command" {
  value = "ssh ${var.ssh_user}@${var.server_ip}"
  description = "SSH connection command"
}
