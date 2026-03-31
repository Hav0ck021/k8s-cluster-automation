#!/bin/bash
set -euo pipefail

# Create log directory if it doesn't exist
LOG_DIR="./log"
if [ ! -d "$LOG_DIR" ]; then
    mkdir -p "$LOG_DIR"
fi

LOG_FILE="$LOG_DIR/config-node.log"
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
  "$@" > /dev/null 2>&1 || error "command failed: $*"
}

if [[ ! ( "$EUID" -eq 0 ) ]]; then
  error "must be run with sudo from a non-root user\n\tusage: sudo ./node.sh"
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

# 3. Installing Kubernetes components and containerd
log "installing kubernetes components and containerd"

check apt-get update
check apt-get install -y kubelet kubectl containerd
check apt-mark hold kubelet kubectl containerd

# 4. Configuring kubelet and network settings
log "configuring kubelet and network settings"
check systemctl enable --now kubelet
check sysctl -w net.ipv4.ip_forward=1
check sysctl -a > /etc/sysctl.conf

# 5. Configuring the cgroup driver for containerd to use systemd
log "configuring containerd cgroup driver"

CONFIG_SYSTEMD_CONTAINERD_PATH=/etc/containerd
if [ ! -d $CONFIG_SYSTEMD_CONTAINERD_PATH ]; then
    check mkdir -p $CONFIG_SYSTEMD_CONTAINERD_PATH
fi

check containerd config default > ${CONFIG_SYSTEMD_CONTAINERD_PATH}/config.toml
check sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' ${CONFIG_SYSTEMD_CONTAINERD_PATH}/config.toml
check systemctl restart containerd

# Final log message
log "kubernetes node setup completed successfully!"