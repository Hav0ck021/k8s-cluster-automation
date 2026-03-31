#!/bin/bash
set -euo pipefail

# Create log directory if it doesn't exist
LOG_DIR="./log"
if [ ! -d "$LOG_DIR" ]; then
    mkdir -p "$LOG_DIR"
fi

LOG_FILE="$LOG_DIR/config-token.log"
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
  error "must be run with sudo from a non-root user\n\tusage: sudo ./token.sh"
fi

# 0. Defining variables for server admin user and his home directory
SERVER_ADMIN_USER=${SUDO_USER:-root}
SERVER_ADMIN_HOME=$(eval echo ~${SERVER_ADMIN_USER})
check chown "$SERVER_ADMIN_USER:$SERVER_ADMIN_USER" "$LOG_DIR"
check chown "$SERVER_ADMIN_USER:$SERVER_ADMIN_USER" "$LOG_FILE"

# 1. Generate or retrieve token
log "generating or retrieving kubernetes join token"
TOKEN=$(
   kubeadm token list | \
   grep -v TOKEN | \
   awk '{print $1}' | \
   head -1
)
if [ -z "$TOKEN" ]; then
    TOKEN=$(kubeadm token create)
fi
log "token: $TOKEN"

# 2. Generate discovery token CA cert hash
log "generating discovery token CA cert hash"
CA_CERT_HASH=$(
   openssl x509 -pubkey -in /etc/kubernetes/pki/ca.crt | \
   openssl rsa -pubin -outform der 2>/dev/null | \
   openssl dgst -sha256 -hex | sed 's/^.* //'
)
log "CA cert hash: sha256:$CA_CERT_HASH"

# 3. Get control plane IP
CONTROLPLANE_IP=$(hostname -I | awk '{print $1}')
CONTROLPLANE_PORT=6443

# 4. Define nodes
NODES=(
    "node-1.lab.net"
    "node-2.lab.net"
)

# 5. Join command
JOIN_CMD="kubeadm join $CONTROLPLANE_IP:$CONTROLPLANE_PORT --token $TOKEN --discovery-token-ca-cert-hash sha256:$CA_CERT_HASH"

log "join command: $JOIN_CMD"

# 6. Connect nodes via SSH
log "connecting nodes to control plane"
for node in "${NODES[@]}"; do
    log "joining node: $node"
    ssh -o StrictHostKeyChecking=no $SERVER_ADMIN_USER@$node "$JOIN_CMD" || error "failed to join node $node"
    log "node $node joined successfully"
done

log "all nodes connected to control plane successfully!"