# Kubernetes experiments on Azure AKS

[中文版](K8S_REPORT_CN.md) · [Back to the project README](../../README.md)

## Summary

I deployed a tool-calling chess AI assistant to Azure's managed Kubernetes (AKS), and all six experiments passed. To save money, the live demo moved to Azure Container Apps afterwards: [open the live demo](https://chess-demo.mangopebble-f033a91c.westus.azurecontainerapps.io) (the first load after idle time takes a moment).

The main lesson: in Kubernetes you only declare the state you want, for example "this service has 1 replica". The cluster keeps pulling the actual state back to the declared one. Self-healing, scaling and rollback all come from that single mechanism.

Azure Container Apps also runs on Kubernetes but does not expose the Kubernetes API, so `kubectl` experiments are not possible there. That is why this uses AKS.

## Architecture and core concepts

![Deployment architecture](images/architecture.svg)

The two MCP servers are separate Deployments, so either one can restart, scale or fail on its own.

| Concept | In one sentence | In this project |
|---|---|---|
| Pod | The smallest unit that runs containers; it can be replaced at any time | One Pod per process |
| Deployment | Declares how many Pods to run and with which image | caddy, web, two MCP servers |
| Service | A stable name and address for a group of Pods | `web` calls `http://mcp-openings:8001` |
| ConfigMap / Secret | Configuration and secrets kept apart from the image | Rate limits / model API key |
| Probe | The cluster regularly asks a Pod whether it is healthy | `/healthz` |
| HPA | Adds or removes replicas based on CPU usage | Experiment 5 |

## Six experiments

All six behaved as expected. The numbers and screenshots come from a real run on this cluster on 2026-12-26.

### 1. Delete a Pod (self-healing)

![Experiment 1 diagram](images/diagram1.svg)

After the `mcp-openings` Pod was deleted, a new one was Ready within 7 seconds. **Why:** the Deployment saw 0 replicas where it wanted 1, so it created one.

![Experiment 1 terminal output](images/exp1.png)

### 2. Scale to 3 replicas

![Experiment 2 diagram](images/diagram2.svg)

The Service's backend list grew to 3 Pod IPs on its own. **Why:** callers only know the Service name, not how many Pods are behind it. This server is stateless, so adding replicas is safe.

![Experiment 2 terminal output](images/exp2.png)

### 3. Release a broken version, then roll back

![Experiment 3 diagram](images/diagram3.svg)

With a non-existent image tag, the new Pod showed ErrImagePull while the old Pod kept running; `rollout undo` restored the Deployment. **Why:** a rolling update removes the old Pod only after the new one is Ready.

![Experiment 3 terminal output](images/exp3.png)

### 4. Stop one service (fault isolation)

![Experiment 4 diagram](images/diagram4.svg)

With `mcp-openings` scaled to 0, the assistant said the opening lookup was unavailable instead of answering from memory, and the other services kept running. **Why:** Kubernetes contains the failure, but the application still has to handle a missing dependency.

![Experiment 4 terminal output](images/exp4.png)

### 5. Load test and autoscaling

![Experiment 5 diagram](images/diagram5.svg)

CPU rose from 2% to 356% (target 50%) and replicas went from 1 to 4; at 3 minutes CPU was down to 131%. **Why:** the HPA percentage is relative to the Pod's `requests` (100m here), not to the whole machine.

![Experiment 5 terminal output](images/exp5.png)

### 6. Rate limiting on the public endpoint

![Experiment 6 diagram](images/diagram6.svg)

Of 7 requests in a row, the first 5 returned 422 (the body was left empty on purpose, so no model quota was used) and the last 2 returned 429. Unknown IPs showed up within a minute of going public, so this protection is needed.

![Experiment 6 terminal output](images/exp6.png)

### Result: a publicly reachable app

Asked from the internet about 1. e4 e5 2. Nf3 Nc6 3. Bb5, the assistant answered Ruy Lopez (C60).

![Chess Agent page served from AKS](images/site.png)

## Problems met

Working on a local kind cluster did not mean it would work in the cloud on the first try.

| Symptom | Cause | Fix |
|---|---|---|
| Cluster creation rejected Standard_B2s | AKS does not allow that size on this subscription | Used the ARM size Standard_B2pls_v2, which is cheaper |
| `az acr build` returned TasksOperationsNotAllowed | The student subscription cannot use cloud builds | Built inside the cluster with BuildKit |
| Image push returned 401 | The auth file inside the Pod was 0 bytes | Generated the file first, then copied it in with `kubectl cp` |
| `web` stuck in CreateContainerConfigError | The referenced Secret did not exist yet | Created `llm-credentials`, then restarted the Deployment |
| Files lost after closing the terminal | Cloud Shell sessions are temporary | The cluster is unaffected; rerun `az aks get-credentials` |

The node is ARM64, so the image must be ARM64 too. Building on the node takes care of that.
