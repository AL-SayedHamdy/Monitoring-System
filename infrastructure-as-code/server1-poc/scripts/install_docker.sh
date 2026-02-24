#!/bin/bash
# Install Docker and Docker Compose on Ubuntu 22.04
# This script is idempotent - safe to run multiple times

set -e  # Exit on error

echo "========================================"
echo "Installing Docker and Docker Compose"
echo "========================================"

# Update system packages
echo "Updating system packages..."
sudo apt-get update
sudo apt-get upgrade -y

# Install prerequisites
echo "Installing prerequisites..."
sudo apt-get install -y \
    apt-transport-https \
    ca-certificates \
    curl \
    gnupg \
    lsb-release \
    software-properties-common

# Add Docker's official GPG key
echo "Adding Docker GPG key..."
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

# Set up the stable repository
echo "Adding Docker repository..."
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker Engine
echo "Installing Docker Engine..."
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Check if Docker is already running
if ! sudo systemctl is-active --quiet docker; then
    echo "Starting Docker service..."
    sudo systemctl start docker
    sudo systemctl enable docker
else
    echo "Docker is already running"
fi

# Add current user to docker group
echo "Adding user to docker group..."
if ! groups | grep -q docker; then
    sudo usermod -aG docker $USER
    echo "User added to docker group. You may need to log out and back in."
else
    echo "User already in docker group"
fi

# Install Docker Compose standalone (v2)
echo "Installing Docker Compose v2..."
DOCKER_COMPOSE_VERSION="2.23.0"
sudo curl -L "https://github.com/docker/compose/releases/download/v${DOCKER_COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# Create docker-compose symlink for compatibility
sudo ln -sf /usr/local/bin/docker-compose /usr/bin/docker-compose

# Verify installation
echo "========================================"
echo "Verification:"
echo "========================================"
docker --version
docker-compose --version

# Configure Docker daemon for production
echo "Configuring Docker daemon..."
sudo tee /etc/docker/daemon.json > /dev/null <<EOF
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  },
  "storage-driver": "overlay2",
  "metrics-addr": "127.0.0.1:9323",
  "experimental": false
}
EOF

# Restart Docker to apply configuration
echo "Restarting Docker with new configuration..."
sudo systemctl restart docker

# Install additional monitoring tools
echo "Installing system monitoring tools..."
sudo apt-get install -y \
    htop \
    iotop \
    net-tools \
    ncdu \
    fail2ban \
    ufw

# Configure fail2ban for SSH protection
echo "Configuring fail2ban..."
sudo systemctl enable fail2ban
sudo systemctl start fail2ban

# Create jail.local for fail2ban
sudo tee /etc/fail2ban/jail.local > /dev/null <<EOF
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 5

[sshd]
enabled = true
port = ssh
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
EOF

sudo systemctl restart fail2ban

echo "========================================"
echo "Docker installation completed!"
echo "========================================"
echo ""
echo "Docker version: $(docker --version)"
echo "Docker Compose version: $(docker-compose --version)"
echo ""
echo "Note: You may need to log out and back in for group changes to take effect."
echo "To test Docker without sudo, run: docker run hello-world"