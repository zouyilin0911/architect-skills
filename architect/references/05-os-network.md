# 05 · 操作系统与网络协议

---

## 一、操作系统（性能视角）

### 1.1 进程 / 线程 / 协程

| 模型 | 切换成本 | 内存 | 适用 |
| --- | --- | --- | --- |
| 进程 | 高（页表切换） | 独立地址空间 | 隔离、多语言 |
| 线程 | 中（内核态） | 共享堆，栈 1~8MB | CPU 密集型、阻塞 IO |
| 协程（goroutine/fiber） | 低（用户态） | KB 级栈，可扩容 | 高并发 IO |

**Go 的 GMP**：G（协程）→ M（内核线程）→ P（逻辑处理器）；work stealing + 网络轮询器（netpoll）让阻塞 IO 不占线程。
**Java 的虚拟线程（Loom）**：JDK21 起，把阻塞调用挂起到载体线程，解决"线程池打满"的经典问题。

### 1.2 IO 模型

- 阻塞 / 非阻塞 / IO 多路复用（select/poll/epoll）/ 信号驱动 / 异步（io_uring）。
- `epoll` 关键：红黑树管理 fd、就绪链表回调、**水平触发（LT）vs 边缘触发（ET）**（ET 必须一次读完，配合非阻塞）。
- 零拷贝：`sendfile`（文件 → socket 不经过用户态）、`mmap`、`splice`；Kafka 用 sendfile 提升吞吐，Netty 用堆外内存 + 池化。
- `io_uring`：Linux 5.1+，共享内存环形队列，减少系统调用，适合高 IOPS 场景。

### 1.3 内存与文件系统

- Page Cache：读缓存由内核管理；**读写文件不 `fsync` 可能丢**（数据库 WAL 的意义）。
- 内存回收与 OOM Killer；`vm.swappiness`、`overcommit`；容器中要限制 Java 堆（`-XX:MaxRAMPercentage`）。
- 页表与大页（HugePage）对 TLB 命中与 GC 有帮助。
- cgroup v2：CPU 配额（cpu.max）、内存（memory.max）、IO（io.max）——K8s 资源限制的底层。

### 1.4 性能排查工具

| 工具 | 用途 |
| --- | --- |
| `top` / `htop` / `pidstat` | CPU、进程级指标 |
| `vmstat` / `iostat` / `sar` | 内存、IO、系统整体 |
| `ss -s` / `netstat` | 连接数、TIME_WAIT |
| `perf top` / `perf record` | 热点函数、火焰图 |
| `bpftrace` / `bcc` | 内核级追踪（IO 延迟、syscall） |
| `jstack` / `jmap` / `async-profiler` | JVM 线程、堆、CPU 火焰图 |
| `pprof`（Go） | CPU/heap/block/mutex |
| `strace` / `ltrace` | 系统调用级定位 |

**方法论**：先看 USE（Utilization / Saturation / Errors），再看 RED（Rate / Errors / Duration），最后才上火焰图。

---

## 二、TCP/IP 与传输层

### 2.1 必知要点

- 三次握手 / 四次挥手；`TIME_WAIT`（2MSL）与 `CLOSE_WAIT`（应用未 close）的区别与排查。
- 拥塞控制：慢启动、拥塞避免、快重传、BBR vs CUBIC（长肥管道 BBR 更优）。
- 滑动窗口、Nagle 算法（`TCP_NODELAY` 关闭以降低延迟）、延迟 ACK。
- 内核参数：`somaxconn`、`tcp_max_syn_backlog`、`tcp_tw_reuse`、`ip_local_port_range`、`rmem/wmem`。
- MTU 与分片、`tcpdump` 抓包分析（`-i any -nn -w x.pcap` → Wireshark）。

### 2.2 HTTP 演进

| 版本 | 关键特性 | 注意 |
| --- | --- | --- |
| HTTP/1.1 | 长连接、管线化（实际少用）、队头阻塞 | 浏览器并发 6 连接/域名 |
| HTTP/2 | 二进制分帧、多路复用、HPACK 头压缩、服务端推送 | **TCP 层仍队头阻塞** |
| HTTP/3 (QUIC) | 基于 UDP、0-RTT、连接迁移、无队头阻塞 | 需 UDP 放通、部分中间设备不友好 |

关键头：`Cache-Control`/`ETag`（缓存）、`Connection: keep-alive`、`Transfer-Encoding: chunked`、`Content-Encoding: gzip/br`、`Range`（大文件/流媒体）。

### 2.3 WebSocket / SSE / 长轮询

| 方案 | 方向 | 协议 | 适用 |
| --- | --- | --- | --- |
| 短轮询 | 拉 | HTTP | 低频、实现最简单 |
| 长轮询 | 拉（挂起） | HTTP | 兼容性极好，服务端占用连接 |
| SSE | 服务端 → 客户端 | HTTP（`text/event-stream`） | 单向推送（通知、AI 流式输出） |
| WebSocket | 双向 | HTTP Upgrade → 帧 | 实时协作、IM、游戏 |

网关注意：WebSocket 需要长连接透传（Nginx `proxy_read_timeout`、`Upgrade` 头），连接数上限与心跳保活；水平扩展需会话粘性或用 Redis 广播。

### 2.4 流媒体

- **HLS**：切片（.ts/.m4s）+ m3u8，兼容性最好（iOS 原生），延迟 6~30s。
- **DASH**：类似 HLS，标准化更好，Web 常用。
- **HTTP-FLV**：低延迟（1~3s），国内直播常用。
- **WebRTC**：UDP + SRTP，延迟 < 500ms，适合会议/连麦，需 STUN/TURN/信令。
- **LL-HLS / CMAF**：把延迟降到 2~5s。
- 架构：推流（RTMP/SRT）→ 转码集群 → 分发（CDN）→ 播放；关键指标：首帧时间、卡顿率、端到端延迟。

### 2.5 序列化与数据协议

| 协议 | 可读性 | 体积 | 性能 | 场景 |
| --- | --- | --- | --- | --- |
| JSON | 高 | 大 | 中 | Web API、调试友好 |
| Protobuf | 低（需 schema） | 小 | 高 | gRPC、内部 RPC、事件 |
| Thrift | 低 | 小 | 高 | 跨语言 RPC（历史） |
| Avro | 低 | 小 | 高 | Kafka + Schema Registry |
| MessagePack | 中 | 中 | 中 | 移动端、Redis 值 |
| 自定义二进制 | 最低 | 最小 | 最高 | 极致性能（游戏/行情） |

**选型要点**：内部高频用 Protobuf；对外 API 用 JSON；事件流用 Avro/Protobuf + Schema Registry（必须做 schema 演进兼容检查）。

---

## 三、DNS / CDN / 负载均衡

- DNS：A/AAAA/CNAME、TTL 与生效延迟、智能解析（地域/运营商）、DNS 劫持与 DoH/DoT。
- CDN：边缘缓存、回源策略、刷新预热、动态加速（全站加速）；缓存键设计（URL + 参数白名单）。
- LB 层次：L4（LVS/F5，转发快，不懂 HTTP）→ L7（Nginx/Envoy/ALB，可路由/鉴权/改写）。
- 健康检查：TCP 探活 vs HTTP 探活（后者更真实）；摘除要快（< 3 次失败），恢复要慢（防抖）。

---

## 四、架构判断要点

- 跨机房调用 > 10ms 就要考虑是否必要；能异步则异步。
- 长连接系统（IM/推送/Gateway）容量瓶颈是**文件描述符与内存**，不是 CPU。
- 任何"全站耗时突增"先看 DNS、LB、证书（过期）、连接池，再看业务。
- 大文件/视频不要过应用服务器（走对象存储 + CDN 直传直取，用签名 URL 授权）。

---

## 五、高频排查剧本

| 症状 | 排查顺序 |
| --- | --- |
| 接口偶发超时 | 网络 RTT（tcpdump/ping）→ 连接池等待 → GC → 慢 SQL → 下游 RT |
| 大量 TIME_WAIT | 短连接过多 → 启用长连接/连接池；调 `tcp_tw_reuse` |
| 带宽打满 | 看包大小与 QPS、开启压缩、静态资源上 CDN |
| 连接被重置 | LB 空闲超时、NAT 超时、服务端 keepalive 配置 |
| 吞吐上不去 CPU 却不高 | IO 等待、锁竞争、线程池/连接池上限、单线程瓶颈 |
