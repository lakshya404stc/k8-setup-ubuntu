#!/bin/bash

# SSH Key Setup Script for Kubernetes Cluster
# This script generates SSH keys and copies them to all nodes

set -e

# Define node IPs
MASTER_IP="192.168.22.30"
WORKER1_IP="192.168.22.31"
WORKER2_IP="192.168.22.32"
NODES=("$MASTER_IP" "$WORKER1_IP" "$WORKER2_IP")

# Define SSH user (change this if needed)
SSH_USER="root"

echo "=== SSH Key Setup for Kubernetes Cluster ==="
echo "Master: $MASTER_IP"
echo "Worker1: $WORKER1_IP" 
echo "Worker2: $WORKER2_IP"
echo "SSH User: $SSH_USER"
echo
echo "📋 IMPORTANT: You will need the ROOT PASSWORD for each node!"
echo "   Make sure you know the password for root@$MASTER_IP"
echo "   Make sure you know the password for root@$WORKER1_IP"
echo "   Make sure you know the password for root@$WORKER2_IP"
echo
echo "🔧 Prerequisites on each node:"
echo "   1. SSH server is running: sudo systemctl start ssh"
echo "   2. Password authentication enabled in /etc/ssh/sshd_config"
echo "   3. Root user has a password set: sudo passwd root"
echo
read -p "Press Enter when you're ready to continue..."
echo

# Check if SSH key already exists
if [ -f ~/.ssh/id_rsa ]; then
    echo "SSH key already exists at ~/.ssh/id_rsa"
    read -p "Do you want to use the existing key? (y/n): " use_existing
    if [[ $use_existing != "y" && $use_existing != "Y" ]]; then
        echo "Generating new SSH key..."
        ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_k8s -N "" -C "ansible-k8s-cluster"
        SSH_KEY_PATH="~/.ssh/id_rsa_k8s"
        echo "New SSH key generated at ~/.ssh/id_rsa_k8s"
    else
        SSH_KEY_PATH="~/.ssh/id_rsa"
        echo "Using existing SSH key at ~/.ssh/id_rsa"
    fi
else
    echo "Generating SSH key..."
    ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N "" -C "ansible-k8s-cluster"
    SSH_KEY_PATH="~/.ssh/id_rsa"
    echo "SSH key generated at ~/.ssh/id_rsa"
fi

echo

# Function to copy SSH key to a node
copy_ssh_key() {
    local node_ip=$1
    echo "Copying SSH key to $SSH_USER@$node_ip..."
    
    # Try to copy the SSH key
    if ssh-copy-id -i ${SSH_KEY_PATH/\~/$HOME}.pub $SSH_USER@$node_ip 2>/dev/null; then
        echo "✓ SSH key successfully copied to $node_ip"
    else
        echo "✗ Failed to copy SSH key to $node_ip"
        echo "Please ensure:"
        echo "  1. The node $node_ip is accessible"
        echo "  2. SSH service is running on the node"
        echo "  3. Password authentication is enabled (temporarily)"
        echo "  4. The user '$SSH_USER' exists and has proper permissions"
        echo
        read -p "Do you want to try again for $node_ip? (y/n): " retry
        if [[ $retry == "y" || $retry == "Y" ]]; then
            echo "Trying again..."
            ssh-copy-id -i ${SSH_KEY_PATH/\~/$HOME}.pub $SSH_USER@$node_ip
        else
            echo "Skipping $node_ip - you'll need to copy the key manually"
            return 1
        fi
    fi
}

# Function to test SSH connection
test_ssh_connection() {
    local node_ip=$1
    echo "Testing SSH connection to $SSH_USER@$node_ip..."
    
    if ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no $SSH_USER@$node_ip "echo 'SSH connection successful'" 2>/dev/null; then
        echo "✓ SSH connection to $node_ip working"
        return 0
    else
        echo "✗ SSH connection to $node_ip failed"
        return 1
    fi
}

# Copy SSH keys to all nodes
echo "=== Copying SSH Keys to All Nodes ==="
failed_nodes=()

for node in "${NODES[@]}"; do
    if copy_ssh_key $node; then
        echo
    else
        failed_nodes+=($node)
        echo
    fi
done

# Test SSH connections
echo "=== Testing SSH Connections ==="
for node in "${NODES[@]}"; do
    test_ssh_connection $node
    echo
done

# Display results
if [ ${#failed_nodes[@]} -eq 0 ]; then
    echo "=== SUCCESS ==="
    echo "✓ SSH keys have been successfully copied to all nodes"
    echo "✓ You can now run the Ansible playbook with:"
    echo "  ansible-playbook -i inventory.ini k8s-cluster-setup.yml"
else
    echo "=== PARTIAL SUCCESS ==="
    echo "✗ Failed to setup SSH for the following nodes:"
    for node in "${failed_nodes[@]}"; do
        echo "  - $node"
    done
    echo
    echo "Please manually copy your SSH key to the failed nodes:"
    echo "  ssh-copy-id -i ${SSH_KEY_PATH/\~/$HOME}.pub $SSH_USER@<node_ip>"
fi

echo
echo "=== SSH Key Information ==="
echo "Private key: ${SSH_KEY_PATH/\~/$HOME}"
echo "Public key: ${SSH_KEY_PATH/\~/$HOME}.pub"
echo
echo "Your public key content:"
cat ${SSH_KEY_PATH/\~/$HOME}.pub

echo
echo "=== Manual Setup Instructions (if needed) ==="
echo "If automatic setup failed, you can manually copy the key:"
echo "1. Copy the public key content above"
echo "2. SSH into each node: ssh $SSH_USER@<node_ip>"
echo "3. Create .ssh directory: mkdir -p ~/.ssh && chmod 700 ~/.ssh"
echo "4. Add the key: echo 'PUBLIC_KEY_CONTENT' >> ~/.ssh/authorized_keys"
echo "5. Set permissions: chmod 600 ~/.ssh/authorized_keys"
