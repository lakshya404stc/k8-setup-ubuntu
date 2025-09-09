# Kubernetes Cluster Setup with Ansible

This guide will help you set up a 3-node Kubernetes cluster using Ansible automation.

## Prerequisites

### On Control Machine (where you run Ansible)
- Ansible installed (`sudo apt install ansible -y`)
- SSH client installed
- Network connectivity to all target nodes

### On Target Nodes (all 3 nodes)
- Ubuntu 20.04+ or Debian 10+
- Root access or sudo privileges
- SSH server running (`sudo systemctl start ssh`)
- Password authentication temporarily enabled (will be disabled after key setup)
- At least 2GB RAM and 2 CPUs per node
- Unique hostname for each node

## Node Information
- **Master**: 192.168.22.30
- **Worker1**: 192.168.22.31  
- **Worker2**: 192.168.22.32

## Step-by-Step Setup

### Step 1: Prepare Your Control Machine

```bash
# Install Ansible
sudo apt update
sudo apt install ansible -y

# Clone or create the playbook files
mkdir k8s-ansible-setup
cd k8s-ansible-setup

# Create the files (inventory.ini, k8s-cluster-setup.yml, setup-ssh.sh)
# Copy the content from the artifacts above
```

### Step 2: Prepare Target Nodes

**Option A: Use the automated preparation script (Recommended)**

Copy the `prepare-nodes.sh` script to each node and run it:

```bash
# On each node (192.168.22.30, 192.168.22.31, 192.168.22.32)
# Copy the prepare-nodes.sh script to the node, then:
chmod +x prepare-nodes.sh
./prepare-nodes.sh
```

**Option B: Manual preparation**

On each target node (192.168.22.30, 192.168.22.31, 192.168.22.32):

```bash
# Install and enable SSH
sudo apt update
sudo apt install -y openssh-server
sudo systemctl enable ssh
sudo systemctl start ssh

# Set root password (you'll need this for SSH key setup)
sudo passwd root

# Enable password authentication temporarily
sudo sed -i 's/#PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
sudo sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config

# Enable root login temporarily
sudo sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config
sudo sed -i 's/PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config

# Restart SSH service
sudo systemctl restart ssh

# Set hostname (run on each node with appropriate name)
sudo hostnamectl set-hostname master    # on 192.168.22.30
sudo hostnamectl set-hostname worker1   # on 192.168.22.31  
sudo hostnamectl set-hostname worker2   # on 192.168.22.32

# Add entries to /etc/hosts on all nodes
echo "192.168.22.30 master" | sudo tee -a /etc/hosts
echo "192.168.22.31 worker1" | sudo tee -a /etc/hosts
echo "192.168.22.32 worker2" | sudo tee -a /etc/hosts
```

**⚠️ IMPORTANT**: Remember the root passwords you set - you'll need them in Step 3!

### Step 3: Setup SSH Key Authentication

```bash
# Make the SSH setup script executable
chmod +x setup-ssh.sh

# Run the SSH setup script
./setup-ssh.sh
```

The script will:
1. Generate SSH keys (if not present)
2. Copy public keys to all nodes
3. Test SSH connections
4. Provide manual setup instructions if needed

### Step 4: Test Ansible Connectivity

```bash
# Test connection to all nodes
ansible -i inventory.ini all -m ping

# Expected output:
# master | SUCCESS => {"changed": false, "ping": "pong"}
# worker1 | SUCCESS => {"changed": false, "ping": "pong"}  
# worker2 | SUCCESS => {"changed": false, "ping": "pong"}
```

### Step 5: Run the Kubernetes Setup Playbook

```bash
# Run the complete playbook
ansible-playbook -i inventory.ini k8s-cluster-setup.yml

# The playbook will take 10-15 minutes to complete
```

### Step 6: Verify Cluster Setup

After the playbook completes successfully:

```bash
# SSH to the master node
ssh root@192.168.22.30

# Check cluster status
kubectl get nodes -o wide
kubectl get pods -A

# You should see all 3 nodes in Ready status
```

## What the Playbook Does

1. **System Preparation**
   - Updates all packages
   - Installs required dependencies
   - Configures system settings (swap off, kernel modules, sysctl)

2. **Container Runtime Setup**
   - Installs and configures containerd
   - Sets up systemd cgroup driver

3. **Kubernetes Installation**
   - Adds Kubernetes repository
   - Installs kubelet, kubeadm, kubectl (v1.28)
   - Holds packages to prevent automatic updates

4. **Master Node Initialization**
   - Runs `kubeadm init` with pod network CIDR
   - Configures kubectl for root user
   - Installs Calico CNI plugin

5. **Worker Node Joining**
   - Generates join command automatically
   - Joins worker nodes to the cluster

6. **Verification**
   - Shows cluster status
   - Creates test nginx deployment

## Troubleshooting

### SSH Connection Issues
```bash
# If SSH fails, try manual key copy:
ssh-copy-id root@192.168.22.30
ssh-copy-id root@192.168.22.31
ssh-copy-id root@192.168.22.32

# Test manual SSH connection:
ssh -o StrictHostKeyChecking=no root@192.168.22.30
```

### Ansible Connectivity Issues
```bash
# Check if nodes are reachable:
ansible -i inventory.ini all -m ping -vvv

# Run playbook with verbose output:
ansible-playbook -i inventory.ini k8s-cluster-setup.yml -vvv
```

### Kubernetes Issues
```bash
# On master node, check logs:
journalctl -xeu kubelet
kubectl get events --all-namespaces

# Reset cluster if needed:
kubeadm reset -f
```

## Security Notes

1. **SSH Keys**: Keep your private keys secure
2. **Firewall**: Consider configuring firewall rules for K8s ports
3. **Root Access**: Consider creating a dedicated user instead of root
4. **Password Auth**: Disable password authentication after key setup

## Required Ports

### Master Node (192.168.22.30)
- 6443: Kubernetes API server
- 2379-2380: etcd server client API
- 10250: Kubelet API
- 10259: kube-scheduler
- 10257: kube-controller-manager

### Worker Nodes (192.168.22.31, 192.168.22.32)
- 10250: Kubelet API
- 30000-32767: NodePort Services

### All Nodes
- 179: Calico BGP
- 4789: Calico VXLAN (if using VXLAN)

## Next Steps

After successful setup:

1. Install kubectl on your local machine
2. Copy admin.conf from master for local access
3. Install Helm for package management
4. Set up monitoring (Prometheus/Grafana)
5. Configure persistent storage
6. Set up ingress controller (NGINX/Traefik)

## Files Created

- `inventory.ini`: Ansible inventory
- `k8s-cluster-setup.yml`: Main playbook
- `setup-ssh.sh`: SSH key setup script
- `join-command.txt`: Generated join command (created during run)

Your Kubernetes cluster will be ready for production workloads!
