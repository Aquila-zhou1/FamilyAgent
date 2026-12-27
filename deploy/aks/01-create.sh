#!/usr/bin/env bash
# Creates resources that consume credit: one VM node, a disk, a load balancer, a public IP, a registry.
set -euo pipefail
cd "$(dirname "$0")"; source env.sh
az group create -n "$RG" -l "$LOCATION" -o none
az acr create -g "$RG" -n "$ACR" --sku Basic -o none
az aks create -g "$RG" -n "$CLUSTER" --tier free \
  --node-count 1 --node-vm-size "$NODE_SIZE" --node-osdisk-size 32 \
  --attach-acr "$ACR" --generate-ssh-keys -o none
az aks get-credentials -g "$RG" -n "$CLUSTER" --overwrite-existing
kubectl get nodes -o wide
