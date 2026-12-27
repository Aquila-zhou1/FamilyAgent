#!/usr/bin/env bash
# Azure for Students blocks ACR Tasks (az acr build), so build with a temporary BuildKit pod
# in the cluster. The node is ARM64, so the image is ARM64 too.
set -euo pipefail
cd "$(dirname "$0")/../.."; source deploy/aks/env.sh
kubectl create ns build
trap 'kubectl delete ns build' EXIT
kubectl -n build run buildkit --image=moby/buildkit:latest --privileged --restart=Never --command -- sleep 3600
kubectl -n build wait --for=condition=Ready pod/buildkit --timeout=180s
tar czf - pyproject.toml uv.lock familyagent eval/fixtures deploy/Dockerfile |
  kubectl -n build exec -i buildkit -- sh -c 'mkdir -p /src /root/.docker && tar xzf - -C /src'
# Short-lived registry login, written to a private temp file and removed right away.
TMP="$(mktemp)"
printf '{"auths":{"%s.azurecr.io":{"auth":"%s","identitytoken":"%s"}}}' "$ACR" \
  "$(printf '00000000-0000-0000-0000-000000000000:' | base64 -w0)" \
  "$(az acr login -n "$ACR" --expose-token --query accessToken -o tsv 2>/dev/null)" > "$TMP"
kubectl -n build cp "$TMP" buildkit:/root/.docker/config.json
rm "$TMP"
kubectl -n build exec buildkit -- buildctl-daemonless.sh build --frontend dockerfile.v0 \
  --local context=/src --local dockerfile=/src/deploy \
  --output "type=image,name=${ACR}.azurecr.io/familyagent:v1,push=true"
