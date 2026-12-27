#!/usr/bin/env bash
# Deploys the app to the existing Container App as one container running all three processes.
# Run in Azure Cloud Shell. The model key is typed at a hidden prompt and never stored in the repo.
set -euo pipefail
RG=${RG:-Chess-demo}
APP=${APP:-chess-demo}
IMAGE=${IMAGE:-ghcr.io/aquila-zhou1/familyagent:v1}

read -rsp "DASHSCOPE_API_KEY (hidden): " KEY; echo
read -rp  "DASHSCOPE_BASE_URL: " BASE_URL
read -rp  "LLM_MODEL: " MODEL
[ -n "$KEY" ] && [ -n "$BASE_URL" ] && [ -n "$MODEL" ] || { echo "All three values are required."; exit 1; }

ENV_ID=$(az containerapp show -g "$RG" -n "$APP" --query properties.environmentId -o tsv)
LOCATION=$(az containerapp show -g "$RG" -n "$APP" --query location -o tsv)

umask 077
SPEC=$(mktemp)
trap 'rm -f "$SPEC"' EXIT
KEY="$KEY" BASE_URL="$BASE_URL" MODEL="$MODEL" ENV_ID="$ENV_ID" LOCATION="$LOCATION" IMAGE="$IMAGE" \
python3 - > "$SPEC" <<'PY'
import json, os
e = os.environ

def container(name, module, env=()):
    return {"name": name, "image": e["IMAGE"], "command": ["python", "-m", module],
            "resources": {"cpu": 0.25, "memory": "0.5Gi"}, "env": list(env)}

def plain(k, v):
    return {"name": k, "value": v}

web = container("web", "familyagent", [
    {"name": "DASHSCOPE_API_KEY", "secretRef": "api-key"},
    plain("DASHSCOPE_BASE_URL", e["BASE_URL"]), plain("LLM_MODEL", e["MODEL"]),
    plain("RATE_LIMIT_PER_MINUTE", "5"), plain("RATE_LIMIT_PER_DAY", "200"),
    plain("MCP_CALL_TIMEOUT_SECONDS", "15")])

# Express environments allow only one container, so all three processes share it.
# If any of them exits, the container exits and gets restarted.
web["command"] = ["bash", "-c",
    "python -m familyagent.mcp_servers.openings_server & "
    "python -m familyagent.mcp_servers.lichess_server & "
    "python -m familyagent & wait -n; exit 1"]
web["resources"] = {"cpu": 0.5, "memory": "1Gi"}

print(json.dumps({
    "location": e["LOCATION"],
    "properties": {
        "environmentId": e["ENV_ID"],
        "configuration": {
            "activeRevisionsMode": "Single",
            "ingress": {"external": True, "targetPort": 8000, "transport": "auto"},
            "secrets": [{"name": "api-key", "value": e["KEY"]}]},
        "template": {
            "containers": [web],
            "scale": {"minReplicas": 0, "maxReplicas": 1}}}}))
PY

az containerapp update -g "$RG" -n "$APP" --yaml "$SPEC" -o none
FQDN=$(az containerapp show -g "$RG" -n "$APP" --query properties.configuration.ingress.fqdn -o tsv)
echo "Deployed: https://$FQDN"
