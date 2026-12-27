#!/usr/bin/env bash
# Runs the experiments and records real output in results.log for the report.
set -uo pipefail
cd "$(dirname "$0")"; source env.sh
exec > >(tee results.log) 2>&1
N="kubectl -n chess"
step() { echo; echo "===== $* ($(date -u +%H:%M:%SZ)) ====="; }

step "0 baseline"; $N get deploy,pods,svc -o wide; kubectl top nodes; $N top pods

step "1 self-healing: delete a pod"
$N get pods -l app=mcp-openings
time { $N delete pod -l app=mcp-openings; $N rollout status deploy/mcp-openings; }
$N get pods -l app=mcp-openings

step "2 manual scaling to 3 replicas"
$N scale deploy/mcp-openings --replicas=3; $N rollout status deploy/mcp-openings
$N get pods -l app=mcp-openings -o wide; $N get endpointslices -l kubernetes.io/service-name=mcp-openings
$N scale deploy/mcp-openings --replicas=1; $N rollout status deploy/mcp-openings

step "3 rolling update: bad image, then rollback"
$N set image deploy/mcp-openings mcp-openings="${ACR}.azurecr.io/familyagent:does-not-exist"
sleep 45; $N get pods -l app=mcp-openings
$N rollout undo deploy/mcp-openings; $N rollout status deploy/mcp-openings
$N rollout history deploy/mcp-openings

step "4 fault isolation: take one MCP server down"
$N scale deploy/mcp-openings --replicas=0; sleep 10; $N get pods
$N exec deploy/web -- python -c "import json,urllib.request as u; r=u.urlopen(u.Request('http://127.0.0.1:8000/agent/chess/ask',data=json.dumps({'question':'What moves make the Sicilian Defense?'}).encode(),headers={'Content-Type':'application/json'}),timeout=90); print(r.read().decode())"
$N scale deploy/mcp-openings --replicas=1; $N rollout status deploy/mcp-openings

step "5 autoscaling (HPA)"
$N autoscale deploy/mcp-openings --cpu-percent=50 --min=1 --max=4
$N run load --image=busybox:1.36 --restart=Never -- sh -c 'for i in $(seq 8); do while true; do wget -qO- http://mcp-openings:8001/healthz >/dev/null; done & done; wait'
for i in $(seq 8); do sleep 30; $N get hpa mcp-openings --no-headers; done
$N get pods -l app=mcp-openings
$N delete pod load; $N delete hpa mcp-openings; $N scale deploy/mcp-openings --replicas=1

step "6 events"; $N get events --sort-by=.lastTimestamp | tail -40
