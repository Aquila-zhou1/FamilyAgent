#!/usr/bin/env bash
# Run this yourself: it asks for your model key with hidden input. Nothing is written to disk.
set -euo pipefail
cd "$(dirname "$0")"
kubectl apply -f ../k8s/00-namespace.yaml
read -rsp "DASHSCOPE_API_KEY: " KEY; echo
read -rp  "DASHSCOPE_BASE_URL: " URL
read -rp  "LLM_MODEL [qwen-plus]: " MODEL
kubectl -n chess create secret generic llm-credentials \
  --from-literal=DASHSCOPE_API_KEY="$KEY" \
  --from-literal=DASHSCOPE_BASE_URL="$URL" \
  --from-literal=LLM_MODEL="${MODEL:-qwen-plus}" \
  --dry-run=client -o yaml | kubectl apply -f -
unset KEY
