#!/usr/bin/env bash
# Same manifests as the local kind setup; only the image name changes.
set -euo pipefail
cd "$(dirname "$0")"; source env.sh
kubectl apply -f ../k8s/00-namespace.yaml -f ../k8s/10-configmap.yaml
kubectl -n chess patch configmap chess-config --type merge \
  -p '{"data":{"RATE_LIMIT_PER_MINUTE":"5","RATE_LIMIT_PER_DAY":"200"}}'
for f in ../k8s/2*.yaml; do
  sed "s#image: familyagent:dev#image: ${ACR}.azurecr.io/familyagent:v1#" "$f" | kubectl apply -f -
done
for d in mcp-openings mcp-lichess web; do kubectl -n chess rollout status deploy/$d --timeout=180s; done
kubectl -n chess get deploy,pods,svc -o wide
