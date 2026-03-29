#!/bin/bash
set -e

ROOT_DIR="$(git rev-parse --show-toplevel)/k8s/configs"

# k8s root directory verification
if [ ! -d "$ROOT_DIR" ]; then
    echo "k8s root directory not found: $ROOT_DIR\n"
    exit 1
fi

NS_FILES=$(grep -rl "kind: Namespace" $ROOT_DIR || true)
OTHER_FILES=$(grep -L "kind: Namespace" $(find $ROOT_DIR -name "*.yaml"))

# 1. Validating all configuration files (.yaml) in all paths
echo -e "validating all config files\n"
if ! OUTPUT=$(kubectl apply --dry-run=client -R -f $ROOT_DIR 2>&1 > /dev/null); then
    echo -e "\t$OUTPUT\n"
    exit 1      
else
    echo -e "validation from configuration files in '$ROOT_DIR' has been successfully!\n"
fi

# 2. Creating all namespaces before other configuration files
echo -e "applying all namespaces\n"
if [ -n "$NS_FILES" ]; then
    for ns in $NS_FILES; do
        REL_PATH="${ns#$ROOT_DIR/}"
        echo -e "\t[namespace] $REL_PATH\n"
        if ! OUTPUT=$(kubectl apply -f $ns 2>&1 > /dev/null); then
            echo -e "\t$OUTPUT\n"
            exit 1
        fi
    done
fi
echo -e "namespaces applied successfully\n"

# 3. Applying remaining configurations like:
#    -  Deployments
#    -  Services
#    -  Volumes
#    and others...
echo -e "applying other configurations\n"
if [ -n "$OTHER_FILES" ]; then
    for config in $OTHER_FILES; do
        REL_PATH="${config#$ROOT_DIR/}"
        echo -e "\t[apply] $REL_PATH\n"
        if ! OUTPUT=$(kubectl apply -f $config 2>&1 > /dev/null); then
            echo -e "\t$OUTPUT\n"
            exit 1
        fi
    done
fi
echo -e "other configurations applied successfully\nall configurations have been deployed in cluster!"