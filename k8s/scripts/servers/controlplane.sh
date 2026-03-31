#!/bin/bash
set -euo pipefail

# Create log directory if it doesn't exist
LOG_DIR="./log"
if [ ! -d "$LOG_DIR" ]; then
    mkdir -p "$LOG_DIR"
fi

LOG_FILE="$LOG_DIR/config-controlplane.log"
if [ ! -f "$LOG_FILE" ]; then
    touch "$LOG_FILE"
fi

# Define logging functions
log() {
  echo -e "[INFO] $1"
  echo -e "[$(date +'%Y-%m-%d %H:%M:%S')] [INFO] $1" >> "$LOG_FILE"
}

error() {
  echo -e "[ERROR] $1" >&2
  echo -e "[$(date +'%Y-%m-%d %H:%M:%S')] [ERROR] $1" >> "$LOG_FILE"
  exit 1
}

check() {
  "$@" || error "command failed: $*" >> "$LOG_FILE"
}

if [[ ! ( "$EUID" -eq 0 ) ]]; then
  error "must be run with sudo from a non-root user\n\tusage: sudo ./controlplane.sh"
fi

# 0. Defining variables for server admin user and his home directory
SERVER_ADMIN_USER=${SUDO_USER:-root}
SERVER_ADMIN_HOME=$(eval echo ~${SERVER_ADMIN_USER})
check chown "$SERVER_ADMIN_USER:$SERVER_ADMIN_USER" "$LOG_DIR"
check chown "$SERVER_ADMIN_USER:$SERVER_ADMIN_USER" "$LOG_FILE"

# 1. Updating server system
log "updating system packages"

check apt-get update
check apt-get install -y apt-transport-https ca-certificates curl gpg

# 2. Defining package resource for updates to K8s
log "configuring kubernetes apt repository"

check install -d -m 0755 /etc/apt/keyrings
check curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.35/deb/Release.key | \
        gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
check echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.35/deb/ /' | \
        tee /etc/apt/sources.list.d/kubernetes.list

# 3. Installing all Kubernetes APIs and containerd
#    (containerd is a personal choice run containers, but you can use another from your choice.)
log "installing kubernetes components and containerd"
check apt-get update
check apt-get install -y kubeadm kubelet kubectl containerd
check apt-mark hold kubeadm kubelet kubectl containerd

# 4. Defining kubelet process to run as a daemon
log "configuring kubelet and network settings"
check systemctl enable --now kubelet
check sysctl -w net.ipv4.ip_forward=1
check sysctl -a > /etc/sysctl.conf

# 5. Configurating the cgroup driver for containerd to use systemd
log "configuring containerd cgroup driver"

CONFIG_SYSTEMD_CONTAINERD_PATH=/etc/containerd
if [ ! -d $CONFIG_SYSTEMD_CONTAINERD_PATH ]; then
    check mkdir -p $CONFIG_SYSTEMD_CONTAINERD_PATH
fi

check containerd config default > ${CONFIG_SYSTEMD_CONTAINERD_PATH}/config.toml
check sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' ${CONFIG_SYSTEMD_CONTAINERD_PATH}/config.toml
check systemctl restart containerd

# 6. Initializing the control plane
log "initializing the kubernetes control plane"
CONTROLPLANE_IP=$(hostname -I | awk '{print $1}')
CONTROLPLANE_PORT=6443
check kubeadm init \
    --control-plane-endpoint=$CONTROLPLANE_IP:$CONTROLPLANE_PORT
export KUBECONFIG=/etc/kubernetes/admin.conf

# 7. Install network plugin for pod network
#    (cilium is used in this case, but you can choose another one)
log "installing cilium network plugin"
CILIUM_CLI_VERSION=$(curl -s https://raw.githubusercontent.com/cilium/cilium-cli/main/stable.txt)
CLI_ARCH=amd64
if [ "$(uname -m)" = "aarch64" ]; then
    CLI_ARCH=arm64;
fi

check curl -L --fail \
    --remote-name-all https://github.com/cilium/cilium-cli/releases/download/${CILIUM_CLI_VERSION}/cilium-linux-${CLI_ARCH}.tar.gz{,.sha256sum}

check sha256sum --check cilium-linux-${CLI_ARCH}.tar.gz.sha256sum
check tar xzvfC cilium-linux-${CLI_ARCH}.tar.gz /usr/local/bin
check rm cilium-linux-${CLI_ARCH}.tar.gz{,.sha256sum}
check cilium install --version 1.19.2

# 8. Configuring kubectl for server admin user
log "configuring kubectl for admin user"
CONFIG_PATH=$SERVER_ADMIN_HOME/.kube/config
check mkdir -p $SERVER_ADMIN_HOME/.kube
check cp /etc/kubernetes/admin.conf $CONFIG_PATH
check chown "${SERVER_ADMIN_USER}:${SERVER_ADMIN_USER}" "${SERVER_ADMIN_HOME}/.kube/config"
check echo 'export KUBECONFIG=$CONFIG_PATH' >> $SERVER_ADMIN_HOME/.bashrc

# Final log message
log "kubernetes control plane setup completed successfully!"