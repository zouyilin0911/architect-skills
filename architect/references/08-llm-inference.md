# 08 · LLM 推理调优 · GPU 调度 · AI 网关

---

## 一、推理性能的基本盘

### 1.1 两阶段

| 阶段 | 计算特征 | 瓶颈 | 关键指标 |
| --- | --- | --- | --- |
| **Prefill**（预填充） | 一次性处理整段 prompt，矩阵乘法密集 | 算力（compute-bound） | TTFT（首 token 延迟） |
| **Decode**（解码） | 逐 token 生成，矩阵-向量乘 | **显存带宽**（memory-bound） | TPOT/ITL（token 间隔）、吞吐 tok/s |

核心公式（决定扩容与成本）：

```
单次生成显存 ≈ 模型权重 + KV Cache
KV Cache ≈ 2 × 层数 × hidden × 序列长度 × batch × dtype字节
吞吐（decode）≈ 显存带宽 / 每 token 需读取的权重字节数   ← batch 越大越接近算力上限
```

- 7B FP16 权重约 14GB；70B FP16 约 140GB（需多卡 TP/PP）。
- KV Cache 常超过权重：长上下文 + 大 batch 时是显存第一杀手。
- 结论：**提高 batch（连续批处理）是提升吞吐最有效的手段；KV Cache 治理是长上下文与高并发的关键。**

### 1.2 关键指标口径

| 指标 | 含义 | 典型目标（在线对话） |
| --- | --- | --- |
| TTFT | 首 token 时间 | < 1s（含排队） |
| TPOT / ITL | 每 token 时间 | 20~50ms（≈20~50 tok/s 体感） |
| 吞吐 | tokens/s（输入+输出） | 按 GPU 型号与 batch |
| Goodput | 满足 SLO 的有效吞吐 | 比裸吞吐更能代表成本 |
| P99 排队时延 | 请求排队等待 | 与 SLO 挂钩 |

**注意**：吞吐与延迟是对立指标，压测必须报告"在 TTFT P99 < X 的前提下"的吞吐，否则没有意义。

---

## 二、KV Cache 技术

| 技术 | 原理 | 收益 | 代价 |
| --- | --- | --- | --- |
| **PagedAttention**（vLLM） | 把 KV Cache 切块（block）+ 页表映射，消除预分配碎片 | 显存利用率 60%→90%+，吞吐 2~4× | 实现复杂，block 管理开销 |
| **连续批处理**（continuous batching） | 请求级调度，完成即退出、新请求立即插入 | 吞吐大幅提升 | 需要调度器，公平性要设计 |
| **前缀缓存**（prefix caching / radix tree） | 相同 system prompt/多轮上下文复用 KV | TTFT 明显下降（长 system prompt 场景） | 命中率依赖请求相似度；显存竞争 |
| **KV 量化**（FP8/INT8、KV cache dtype） | KV 存低精度 | 显存减半 → 更大 batch/更长上下文 | 精度损失，需评测 |
| **Chunked Prefill** | 长 prompt 分块与 decode 混合调度 | 改善长请求导致的卡顿 | 调度复杂度 |
| **注意力变体**（MQA/GQA/MLA） | 减少 KV head 数（共享 KV） | KV 显存降 4~8×（DeepSeek MLA 更激进） | 需模型层面支持 |
| **KV 卸载/分层** | 冷 KV 放 CPU/远端（LMCache、Mooncake 式 KVCache 池化） | 支持超长上下文与跨实例复用 | 传输延迟，架构复杂 |

### 2.1 KV Cache 池化（进阶架构）

- 思路：把 KV Cache 当作**可共享的一等资源**，跨请求/跨实例（甚至跨节点）复用，用 RDMA/高速网络传输。
- 收益：多轮对话、RAG 相同上下文、Agent 长会话场景 TTFT 显著下降、GPU 利用率提升。
- 难点：一致性（模型/权重版本必须一致）、淘汰策略（LRU + 长度/热度）、传输带宽、故障隔离。
- 代表：LMCache、Mooncake、AIBrix 的 KV 缓存感知路由。

---

## 三、量化与压缩

| 方案 | 位宽 | 精度损失 | 适用 | 备注 |
| --- | --- | --- | --- | --- |
| FP16/BF16 | 16 | 无 | 基线 | BF16 训练/推理更稳 |
| FP8（E4M3/E5M2） | 8 | 很小 | H100/L40S 等新卡 | 硬件原生，首选生产方案 |
| INT8（SmoothQuant） | 8 | 小 | 通用 GPU | 需校准 |
| INT4（GPTQ/AWQ） | 4 | 中（依赖模型与任务） | 显存受限、离线/成本敏感 | AWQ 通常优于 GPTQ |
| GGUF（llama.cpp） | 2~8 | 视量化等级 | 端侧/CPU | Q4_K_M 性价比高 |
| KV Cache 量化 | 8/4 | 小~中 | 长上下文 | 与权重量化独立 |
| 蒸馏/剪枝/稀疏 | — | 中~大 | 专用小模型 | 需再训练 |

**评测方法**：perplexity（趋势参考）+ 任务基准（MMLU/GSM8K/业务集）+ **A/B 人工评审** + 回归对比集；量化后必须验证：长上下文、代码、数学、JSON 结构化输出这几类容易崩的能力。

**实践**：优先 FP8；显存不够再 INT4（AWQ），并保留 FP16 兜底路由；量化模型单独版本号，禁止静默替换。

---

## 四、其他推理加速

- **投机解码（Speculative Decoding）**：小模型草稿 + 大模型校验，2~3× 加速；代价是显存与实现复杂度（EAGLE/Medusa）。
- **并行策略**：TP（张量并行，单机内 NVLink）> PP（流水并行）> EP（专家并行，MoE）；跨机优先 PP/EP，TP 跨机会被网络拖死。
- **编译优化**：TensorRT-LLM、Torch.compile、CUDA Graph（减少 kernel launch 开销，decode 小 batch 收益明显）。
- **算子融合 + FlashAttention**：减少显存读写。
- **结构化输出**：约束解码（grammar/JSON schema）会降低吞吐 10~30%，要评估。
- **路由降级**：简单请求走小模型，复杂请求走大模型（成本可降 50%+）。

---

## 五、GPU 调度

### 5.1 显存与算力调度

| 手段 | 说明 |
| --- | --- |
| MIG（A100/H100） | 物理切分 GPU（1g.5gb 等），强隔离，适合多租户小模型 |
| 时间片共享 | 多容器共享 GPU，显存隔离弱，易 OOM，生产慎用 |
| HAMi / 阿里 cGPU / 火山 | 显存与算力按比例分配（vGPU），提高小模型密度 |
| 拓扑感知调度 | 同 NVLink 域内放置 TP 组，避免跨机 TP |
| Gang Scheduling | 多卡作业整组调度，避免"占着卡等卡"（Volcano/Kueue） |
| 优先级与抢占 | 在线高优、离线可被抢占（Spot + checkpoint） |
| 弹性伸缩 | 基于队列长度/GPU 利用率（KEDA + 自定义指标），冷启动要预热 |

### 5.2 队列与配额（多租户平台）

- 队列分层：在线（保 SLA）、离线批处理（低优、可抢占）、训练（长任务、Gang）。
- 配额：按团队/项目限 GPU 数与并发；超卖要谨慎。
- 公平性：DRF/加权公平队列，避免大租户饿死小租户。
- 成本归集：按 GPU·秒 计费，暴露到团队看板。

### 5.3 关键监控

GPU 利用率（但要区分"显存占用"与"SM 活跃"）、显存使用、SM occupancy、NVLink/PCIe 带宽、队列长度、TTFT/TPOT、OOM 次数、请求失败率。

---

## 六、AI 网关（含 AIBrix）

### 6.1 为什么需要 AI 网关

统一入口 + 统一治理：多模型/多副本路由、鉴权与配额、限流与排队、Prompt/响应审计、缓存、成本核算、灰度与 A/B、故障转移、可观测（token 级指标）。

### 6.2 核心能力清单

| 能力 | 说明 |
| --- | --- |
| 协议适配 | OpenAI 兼容 API 作为事实标准；同时适配 Anthropic/Gemini/自研 |
| 路由 | 按模型名/租户/成本/负载/延迟；**KV Cache 感知路由**（把相同前缀请求打到同一副本，命中前缀缓存） |
| 负载均衡 | 最少排队、least-KV-blocks、一致性哈希（会话/前缀亲和） |
| 限流与配额 | 按 token/s、并发数、请求数；租户级与 key 级 |
| 故障转移 | 副本健康检查、重试（注意幂等）、降级到小模型 |
| 缓存 | 精确缓存（同 prompt）与语义缓存（相似度，慎用）、前缀缓存协同 |
| 安全 | 内容审核、PII 脱敏、Prompt 注入防护、输出过滤 |
| 成本 | token 计量、按租户账单、预算告警 |
| 观测 | 全链路 trace、TTFT/TPOT、token 吞吐、成本 |

### 6.3 AIBrix（vLLM 生态的 Kubernetes AI 基础设施）

定位：在 K8s 上做 **LLM 推理的分布式基础设施**（不只是网关），核心能力：

- **高密度 LoRA 管理**：多 LoRA adapter 共享同一 base model，动态加载/卸载（`ModelAdapter`），把"每租户一个模型"变成"一个 base + N 个 adapter"，显存利用率大幅提升。
- **分布式 KV Cache**：跨实例 KV 复用（前缀感知路由 + KV 传输），降低长上下文 TTFT。
- **LLM-aware 路由与自动扩缩**：基于队列长度/GPU 缓存利用率的弹性伸缩（替代 HPA 的 CPU 指标）；缓存感知负载均衡。
- **异构 GPU 与多引擎**：统一抽象 vLLM/SGLang 等运行时。
- **可观测**：token 级指标、缓存命中率、GPU 利用率。
- 部署形态：K8s Operator + CRD（`ModelAdapter`、`Cache` 等）+ 网关（AIBrix Gateway，Envoy 扩展）。

**对比**：vLLM 是推理引擎（单实例高性能）；SGLang 强在结构化生成与前缀复用；AIBrix 是**平台层**（编排 + 缓存 + 路由 + 弹性）；Istio/Envoy 是通用网关（需扩展才能做 token 级治理）。

### 6.4 选型建议

| 场景 | 建议 |
| --- | --- |
| 单团队、少量模型、自建 | vLLM + Nginx/Envoy + 自研轻量路由 |
| 多租户、多模型、要弹性 | AIBrix / KServe + Istio + vLLM |
| 只调 API、不自建 | 云厂商 AI 网关 / LiteLLM / OneAPI 类代理 |
| 极低延迟单模型 | 专用部署 + TensorRT-LLM/TRT-LLM + 固定副本 |

---

## 七、容量与成本估算模板

```
日请求 = 100w，平均输入 1500 token，输出 400 token
日 token = 100w × 1900 ≈ 1.9B token
单卡（A100 80G，7B FP16，batch 32）实测 ≈ 2500 tok/s（混合场景）
日可服务 token = 2500 × 86400 ≈ 216M / 卡
所需卡数 ≈ 1.9B / 216M ≈ 9 卡（不含冗余）→ 生产 ×1.5 冗余 ≈ 14 卡
成本 ≈ 卡数 × 单卡月成本
```

优化杠杆排序：**提高 GPU 利用率（batching/前缀缓存）> 路由降级（小模型）> 量化 > 投机解码**。

---

## 八、常见坑

- 只看 GPU 利用率高就以为效率高 —— 可能是无效重算/等待，要看 Goodput。
- 长 prompt 占满 KV Cache 导致短请求排队（缺公平调度）→ 用 chunked prefill + 优先级队列。
- 压测用固定短 prompt，上线后长上下文 OOM。
- 量化后未评测长上下文与结构化输出，线上 JSON 解析失败率飙升。
- 网关重试导致重复计费/重复生成；流式响应中断未做补偿。
- 多副本但没做会话亲和，前缀缓存命中率为 0。
