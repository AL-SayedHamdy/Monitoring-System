# Main Terraform Configuration for Server 3 (VPS)
# This configures an existing VPS server as Load Balancer + DNS

# ========================================
# Verify Server Connectivity
# ========================================
resource "null_resource" "server3_existing" {
  # This represents your existing VPS at 74.208.234.121

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  # Ensure server is reachable
  provisioner "remote-exec" {
    inline = [
      "echo 'Server 3 (Load Balancer) is reachable'",
      "uname -a",
      "lsb_release -a"
    ]
  }
}

# ========================================
# Configure Firewall Rules
# ========================================
resource "null_resource" "firewall_rules" {
  depends_on = [null_resource.server3_existing]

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

      # Allow HTTP/HTTPS
      "sudo ufw allow 80/tcp",
      "sudo ufw allow 443/tcp",

      # Allow HAProxy stats
      "sudo ufw allow 8404/tcp",

      # Allow DNS
      "sudo ufw allow 53/tcp",
      "sudo ufw allow 53/udp",

      # Reload UFW
      "sudo ufw reload",
      "sudo ufw status verbose"
    ]
  }
}

# ========================================
# Install HAProxy
# ========================================
resource "null_resource" "install_haproxy" {
  depends_on = [null_resource.firewall_rules]

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  provisioner "remote-exec" {
    inline = [
      "sudo apt-get update",
      "sudo apt-get install -y haproxy"
    ]
  }
}

# ========================================
# Install dnsmasq
# ========================================
resource "null_resource" "install_dnsmasq" {
  depends_on = [null_resource.install_haproxy]

  connection {
    type        = "ssh"
    user        = var.ssh_user
    private_key = file(var.ssh_private_key_path)
    host        = var.server_ip
  }

  provisioner "remote-exec" {
    inline = [
      "sudo apt-get install -y dnsmasq"
    ]
  }
}

# ========================================
# Outputs
# ========================================
output "server_ip" {
  value       = var.server_ip
  description = "IP address of Server 3"
}

output "haproxy_url" {
  value       = "http://${var.server_ip}"
  description = "HAProxy Load Balancer URL"
}

output "haproxy_stats_url" {
  value       = "http://${var.server_ip}:8404"
  description = "HAProxy Statistics Dashboard URL"
}

output "ssh_command" {
  value       = "ssh ${var.ssh_user}@${var.server_ip}"
  description = "SSH connection command"
}
