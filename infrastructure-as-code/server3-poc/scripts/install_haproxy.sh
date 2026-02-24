#!/bin/bash
# Install and configure HAProxy on Ubuntu 22.04

set -e

echo "Installing HAProxy..."

# Update package list
apt-get update

# Install HAProxy
apt-get install -y haproxy

# Enable HAProxy service
systemctl enable haproxy

echo "HAProxy installation complete!"
echo "Service status:"
systemctl status haproxy --no-pager
