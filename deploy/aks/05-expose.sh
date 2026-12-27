#!/usr/bin/env bash
# Puts the app on the public internet at https://<label>.<region>.cloudapp.azure.com
set -euo pipefail
cd "$(dirname "$0")"; source env.sh
sed -e "s/__HOST__/$HOST/" -e "s/__DNS_LABEL__/$DNS_LABEL/" manifests/caddy.yaml | kubectl apply -f -
kubectl -n chess rollout status deploy/caddy --timeout=180s
kubectl -n chess get svc caddy
echo "Open https://$HOST (the first certificate can take a minute)"
