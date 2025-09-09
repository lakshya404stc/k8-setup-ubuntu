#!/bin/bash

# Node Preparation Script
# Run this script ON EACH NODE (192.168.22.30, 192.168.22.31, 192.168.22.32)
# to prepare them for SSH key-based authentication

echo "=== Kubernetes Node Preparation Script ==="
echo "Run this script on each node: 192.168.22.30, 192.168.22.31, 192.168.22.32"
echo

# Get current IP to show which node this is
CURRENT_IP=$(hostname -I | awk '{print $1}')
echo "Current node IP: $CURRENT_IP"
echo

# Update system
echo "📦 Updating system packages..."
sudo apt update

# Install SSH server if not installed
echo "🔧 Installing/enabling SSH server..."
sudo apt install -y openssh-server

# Enable and start SSH service
sudo systemctl enable ssh
sudo systemctl start ssh

# Check SSH status
if sudo systemctl is-active --quiet ssh; then
    echo "✅ SSH service is running"
else
    echo "❌ SSH service failed to start"
    sudo systemctl status ssh
fi

# Backup SSH config
echo "📝 Backing up SSH configuration..."
sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup.$(date +%Y%m%d_%H%M%S)

# Enable password authentication (temporarily)
echo "🔑 Enabling password authentication..."
sudo sed -i 's/#PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
sudo sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
sudo sed -i 's/#PubkeyAuthentication yes/PubkeyAuthentication yes/' /etc/ssh/sshd_config

# Enable root login (temporarily - will be secured after key setup)
echo "🏠 Enabling root SSH login..."
sudo sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config
sudo sed -i 's/PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config
sudo sed -i 's/PermitRootLogin no/PermitRootLogin yes/' /etc/ssh/sshd_config

# Restart SSH service
echo "🔄 Restarting SSH service..."
sudo systemctl restart ssh

# Set root password if not set
echo "🔐 Setting up root password..."
echo "Please set a password for the root user:"
sudo passwd root

# Set hostname based on IP
echo "🏷️  Setting hostname based on IP..."
case $CURRENT_IP in
    "192.168.22.30")
        sudo hostnamectl set-hostname master
        echo "Hostname set to: master"
        ;;
    "192.168.22.31")
        sudo hostnamectl set-hostname worker1
        echo "Hostname set to: worker1"
        ;;
    "192.168.22.32")
        sudo hostnamectl set-hostname worker2
        echo "Hostname set to: worker2"
        ;;
    *)
        echo "⚠️  IP $CURRENT_IP doesn't match expected IPs. Please set hostname manually:"
        echo "   sudo hostnamectl set-hostname <master|worker1|worker2>"
        ;;
esac

# Add hosts entries
echo "📝 Adding hosts entries..."
sudo tee -a /etc/hosts << EOF
192.168.22.30 master
192.168.22.31 worker1
192.168.22.32 worker2
EOF

# Create .ssh directory for root (if it doesn't exist)
echo "📁 Preparing SSH directory for root..."
sudo mkdir -p /root/.ssh
sudo chmod 700 /root/.ssh

# Show current SSH configuration
echo
echo "=== Current SSH Configuration ==="
echo "SSH Service Status:"
sudo systemctl status ssh --no-pager -l

echo
echo "SSH Configuration:"
grep -E "PasswordAuthentication|PubkeyAuthentication|PermitRootLogin" /etc/ssh/sshd_config

echo
echo "Current Hostname: $(hostname)"
echo "Current IP: $CURRENT_IP"

echo
echo "=== Node Preparation Complete! ==="
echo "✅ SSH server is installed and running"
echo "✅ Password authentication is enabled"
echo "✅ Root login is enabled"
echo "✅ Root password is set"
echo "✅ Hostname is configured"
echo "✅ Hosts entries are added"
echo
echo "🔒 SECURITY NOTE: After SSH keys are set up, we'll:"
echo "   - Disable password authentication"
echo "   - Restrict root login to key-only"
echo "   - Remove temporary password access"
echo
echo "Next steps:"
echo "1. Run this script on all other nodes"
echo "2. Run setup-ssh.sh from your control machine"
echo "3. Run the Ansible playbook"

# Test SSH connectivity
echo
echo "🧪 Testing SSH connectivity..."
echo "You can test SSH access from your control machine with:"
echo "   ssh root@$CURRENT_IP"
