#!/bin/bash
ROOT_DIR="$(git rev-parse --show-toplevel)/k8s/configs"

# k8s root directory verification
if [ ! -d "$ROOT_DIR" ]; then
    echo "k8s root directory not found: $ROOT_DIR\n"
    exit 1
fi

NS_FILES=$(grep -rl "kind: Namespace" $ROOT_DIR || true)

# 1. Deleting all namespaces
echo -e "deleting all namespaces\n"
if [ -n "$NS_FILES" ]; then
    for ns in $NS_FILES; do
        REL_PATH="${ns#$ROOT_DIR/}"
        echo -e "\t[namespace] $REL_PATH\n"
        if [ ! OUTPUT=$(kubectl delete -f $ns 2>&1 > /dev/null) ]; then
            echo -e "$OUTPUT\n"
            exit 1
        fi
    done
    echo -e "namespaces deleted successfully\n"
fi