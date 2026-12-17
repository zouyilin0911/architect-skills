# 07 · 编程语言与运行时

---

## 一、选型维度

| 维度 | 权重场景 |
| --- | --- |
| 性能（延迟/吞吐/内存） | 交易、网关、推理服务 |
| 并发模型 | 高连接数（IM/推送/长连接） |
| 生态与库 | 业务开发速度 |
| 团队熟悉度 | **多数项目的第一权重** |
| 招聘与维护成本 | 长期团队建设 |
| 部署与启动 | Serverless/边缘（冷启动） |
| 安全与内存安全 | 基础设施、加密组件 |

**结论先行**：业务系统看团队（Java/Go/Python 三选一）；基础设施看性能与内存安全（Go/Rust/C++）；数据与 AI 看生态（Python/Scala/Java）。

---

## 二、主流语言画像

### Java

- 生态最全（Spring、中间件客户端、大数据）；JVM 成熟（JIT、GC 调优、可观测）。
- 并发：线程池 + 虚拟线程（JDK21 Loom）；GC：G1（默认）/ZGC（低延迟，大堆）/Shenandoah。
- 痛点：内存占用高、启动慢（GraalVM native-image 可缓解，但生态受限）、代码啰嗦。
- 适合：大型业务系统、交易、企业应用。

### Go

- 极简并发（goroutine + channel）、编译快、部署单二进制、内存占用低。
- GC：并发三色标记，STW < 1ms；注意逃逸分析与对象复用（`sync.Pool`）。
- 生态：云原生事实标准（K8s、Docker、etcd、Prometheus、Istio 控制面）。
- 痛点：泛型较弱、错误处理啰嗦、缺少成熟 ORM/企业级框架。
- 适合：网关、中间件、高并发服务、CLI、云原生组件。

### Rust

- 无 GC + 所有权模型 → 内存安全 + 极致性能；async（tokio）。
- 痛点：学习曲线陡、编译慢、开发效率低、招人难。
- 适合：基础设施（数据库、代理、WASM 运行时）、对延迟与内存极敏感的场景。

### Python

- 生态无敌（AI/数据/脚本）；开发效率高。
- 性能：GIL 限制 CPU 并行（3.13 free-threaded 实验性）；CPU 密集用 multiprocessing/C 扩展/Cython/Rust 扩展。
- 适合：AI/ML、数据处理、脚本、内部工具；**高并发服务不推荐**（除非 async + 合理架构）。

### TypeScript / Node.js

- 前后端统一、事件循环适合 IO 密集；生态庞大（npm）。
- 注意：单线程 + 阻塞代码会拖垮全进程；CPU 密集用 worker_threads 或独立服务。
- 适合：BFF、SSR、实时 Web、工具链。

### Scala / Kotlin / C# / C++

- Scala：Spark/Flink 生态（数据工程），学习成本高。
- Kotlin：Android + 后端（Ktor/Spring），Java 生态互操作。
- C#：.NET 生态、性能不错（尤其 gRPC/游戏/Unity）。
- C++：极致性能（游戏、交易、数据库内核），内存管理风险高。

---

## 三、关键运行时概念

- **GC**：吞吐 vs 延迟的取舍；大堆 → 更长单次停顿（ZGC/Shenandoah 缓解）；频繁 Full GC 先查内存泄漏与晋升失败。
- **内存模型**：栈/堆/直接内存（Direct Buffer 泄漏常见于 Netty）；容器内要感知 cgroup 限制。
- **JIT vs AOT**：预热（Java 需 warmup，压测要跑够时间）；Go/Rust 静态编译无预热但峰值优化空间小。
- **协程调度**：Go 的 GOMAXPROCS 与容器 CPU limit 不匹配会导致调度抖动（`automaxprocs`）。
- **FFI / 跨语言**：cgo 有开销；跨语言优先 RPC（gRPC）或进程隔离，不要在主链路上频繁跨语言调用。

---

## 四、跨语言与多语言架构

- 统一接口层：Protobuf + gRPC（内部），OpenAPI（对外）。
- 统一可观测：OpenTelemetry SDK（各语言）。
- 统一构建与交付：每个服务一个镜像 + 标准健康检查/指标端点。
- 语言边界原则：**按团队与领域划分，不按技术偏好划分**；同一领域内不要混用多种语言。

---

## 五、选型结论模板

> 选择 **Go**：团队已有 Go 经验，服务以 IO 密集为主，需要低内存与快速启动以支撑高密度部署；放弃 Java 的丰富生态换部署效率。
> 代价：缺少成熟 ORM，复杂业务需要自建分层；招聘池小于 Java。
> 失效条件：若团队以 Java 为主或业务需要大量 Spring 生态组件，改回 Java + Spring Boot。

---

## 六、常见误区

- "性能必须用 C++/Rust" —— 多数业务瓶颈在 IO 与 SQL，不在语言。
- "Python 慢所以不能用" —— 用在对的地方（AI/数据），并把重活交给底层库。
- "微服务必须多语言" —— 多语言是组织结果，不是架构目标。
- 忽视冷启动：Serverless/FaaS 下 JVM/Node 冷启动可能是主要延迟来源。
