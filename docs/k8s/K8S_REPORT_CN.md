# 在 Azure AKS 上做 Kubernetes 实验

[English](K8S_REPORT.md) · [返回项目首页](../../README_CN.md)

## 一页看懂

我把一个会调用工具的国际象棋 AI 助手部署到了 Azure 的托管 Kubernetes（AKS），六个实验全部跑通。实验结束后，为了省钱，在线演示迁到了 Azure Container Apps：[打开在线演示](https://chess-demo.mangopebble-f033a91c.westus.azurecontainerapps.io)（闲置后首次打开需要等一会）。

最大的收获：在 Kubernetes 里你只声明“想要什么状态”，例如“这个服务要有 1 个副本”。集群不停地把实际状态拉回到声明的状态，自愈、扩容和回滚都来自这一个机制。

Azure Container Apps 底层也是 Kubernetes，但不开放 Kubernetes API，`kubectl` 实验做不了，所以这里用 AKS。

## 架构与核心概念

![部署架构](images/architecture_cn.svg)

两个 MCP 服务是独立的 Deployment，任何一个都能单独重启、扩容或出故障。

| 概念 | 一句话理解 | 在本项目里 |
|---|---|---|
| Pod | 运行容器的最小单位，随时可能被替换 | 每个进程一个 Pod |
| Deployment | 声明要几个 Pod、用哪个镜像 | caddy、web、两个 MCP 服务 |
| Service | 给一组 Pod 一个固定的名字和地址 | `web` 用 `http://mcp-openings:8001` 访问 |
| ConfigMap / Secret | 配置与密钥和镜像分开存放 | 限流参数 / 模型 key |
| 探针 | 集群定期问 Pod“你还好吗” | `/healthz` |
| HPA | 按 CPU 使用率自动增减副本 | 实验 5 |

## 六个实验

六个实验都符合预期。下面的数字和截图来自 2026-12-26 在这个集群上的实际运行。

### 实验 1：删掉一个 Pod（自愈）

![实验 1 示意图](images/diagram1_cn.svg)

删掉 `mcp-openings` 的 Pod 后，7 秒内新 Pod 就绪。**理解：** Deployment 发现实际副本数是 0、期望是 1，于是补一个。

![实验 1 终端记录](images/exp1.png)

### 实验 2：扩到 3 个副本

![实验 2 示意图](images/diagram2_cn.svg)

Service 的后端列表自动变成 3 个 Pod IP。**理解：** 调用方只认 Service 名字，不需要知道后面有几个 Pod。这个服务是无状态的，所以可以直接加副本。

![实验 2 终端记录](images/exp2.png)

### 实验 3：发布坏版本再回滚

![实验 3 示意图](images/diagram3_cn.svg)

把镜像标签改成不存在的值，新 Pod 报 ErrImagePull，旧 Pod 一直在运行，`rollout undo` 后恢复。**理解：** 滚动更新要等新 Pod 就绪才下线旧 Pod。

![实验 3 终端记录](images/exp3.png)

### 实验 4：停掉一个服务（故障隔离）

![实验 4 示意图](images/diagram4_cn.svg)

把 `mcp-openings` 缩到 0 再提问，助手回答开局查询服务暂时不可用，没有凭记忆编造，其他服务照常运行。**理解：** K8s 负责隔离故障，应用还要自己处理“依赖不在”的情况。

![实验 4 终端记录](images/exp4.png)

### 实验 5：压测触发自动扩容

![实验 5 示意图](images/diagram5_cn.svg)

CPU 从 2% 升到 356%（目标 50%），副本从 1 扩到 4；3 分钟时降到 131%。**理解：** HPA 的百分比相对的是 `requests`（这里是 100m），不是整台机器。

![实验 5 终端记录](images/exp5.png)

### 实验 6：公网限流

![实验 6 示意图](images/diagram6_cn.svg)

连续发 7 个请求，前 5 个返回 422（请求体故意留空，不消耗模型额度），后 2 个返回 429。上线不到一分钟就有陌生 IP 来访问，公开服务需要这层保护。

![实验 6 终端记录](images/exp6.png)

### 成果：公网可访问的应用

从公网提问 1. e4 e5 2. Nf3 Nc6 3. Bb5，助手回答 Ruy Lopez（C60）。

![部署在 AKS 上的 Chess Agent 网页](images/site.png)

## 踩过的坑

本地 kind 能跑，不代表云上一次就能跑通。

| 现象 | 原因 | 解决办法 |
|---|---|---|
| 建集群时拒绝 Standard_B2s | 该订阅下 AKS 不允许这个机型 | 改用 ARM 的 Standard_B2pls_v2，单价更低 |
| `az acr build` 报 TasksOperationsNotAllowed | 学生订阅不能用云端构建 | 在集群里用 BuildKit 构建 |
| 推送镜像返回 401 | Pod 里的认证文件是 0 字节 | 先在本地生成文件，再用 `kubectl cp` 拷入 |
| `web` 处于 CreateContainerConfigError | 引用的 Secret 还不存在 | 创建 `llm-credentials` 后重启 Deployment |
| 终端关闭后文件丢失 | Cloud Shell 是临时会话 | 集群不受影响，重新执行 `az aks get-credentials` |

因为节点是 ARM64，镜像也必须是 ARM64。在节点上构建自然满足这一点。
