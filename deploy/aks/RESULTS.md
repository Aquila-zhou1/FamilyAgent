# AKS experiment results (2026-12-26, westus, 1 x Standard_B2pls_v2 ARM64, Kubernetes v1.36.6)

| Experiment | What was done | Observed |
|---|---|---|
| Self-healing | deleted the mcp-openings pod | new pod Ready in 7 s |
| Scaling | replicas 1 -> 3 -> 1 | 3 pod IPs listed in the Service's EndpointSlice |
| Bad rollout | set a non-existent image tag, then `rollout undo` | new pod ErrImagePull, old pod kept Running |
| Autoscaling | HPA 50% CPU, 1-4 replicas, busybox load | CPU 2% -> 356%, scaled 1 -> 4, 131% after 3 min |
| Fault isolation | mcp-openings replicas 0, asked about the Sicilian Defense | said the openings tool server is unavailable, no invented answer; other pods stayed Running |
| Rate limit | 7 POSTs of `{}` to the public /agent/chess/ask | requests 1-5 -> 422, 6-7 -> 429 |
| Public access | https://chess-f82dc030.westus.cloudapp.azure.com | valid TLS certificate; asked about 1.e4 e5 2.Nf3 Nc6 3.Bb5, answered Ruy Lopez (C60) |

Problems met:
- AKS rejected Standard_B2s for this student subscription; used Standard_B2pls_v2.
- `az acr build` returned TasksOperationsNotAllowed; built with BuildKit in the cluster.
- The web pod stays in CreateContainerConfigError until the `llm-credentials` Secret exists.
- The BuildKit image push returned 401 because the docker config.json in the pod was 0 bytes; wrote it locally and copied it with `kubectl cp`.

Report: [docs/k8s/K8S_REPORT.md](../../docs/k8s/K8S_REPORT.md)
