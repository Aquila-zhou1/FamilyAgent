#!/usr/bin/env bash
# ./99-stop-or-delete.sh stop    -> stops the VM (disk, public IP and registry still cost a little)
# ./99-stop-or-delete.sh start
# ./99-stop-or-delete.sh delete  -> removes everything this project created on AKS
set -euo pipefail
cd "$(dirname "$0")"; source env.sh
case "${1:-}" in
  stop)   az aks stop  -g "$RG" -n "$CLUSTER" ;;
  start)  az aks start -g "$RG" -n "$CLUSTER" ;;
  delete) az group delete -n "$RG" ;;
  *) echo "usage: $0 stop|start|delete"; exit 1 ;;
esac
