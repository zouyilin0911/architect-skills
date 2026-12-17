# 10 · 云原生 · 容器 · Service Mesh · 代理

---

## 一、Docker 与镜像

### 1.1 核心机制

- **namespace**（隔离：pid/net/mnt/uts/ipc/user）+ **cgroup**（限制：CPU/内存/IO）+ **capabilities**（权限）。
- 分层文件系统（overlay2）：每层只读，写时复制；镜像层共享 → 镜像体积直接影响拉取与启动。
- 容器不是轻量虚拟机：**共享内核**，隔离弱于 VM（安全敏感场景用 gVisor/Kata/Firecracker）。

### 1.2 镜像优化

- 多阶段构建（build 阶段与运行阶段分离）；基础镜像用 distroless/alpine（注意 glibc 兼容）。
- 合并 RUN 减少层数、清理缓存、`.dockerignore`。
- 非 root 运行、只读根文件系统、最小 capabilities（`drop: ALL`）。
- 镜像扫描（Trivy/Grype）+ 签名（cosign）+ SBOM。
- 可复现构建：固定依赖版本与基础镜像 digest。

---

## 二、Kubernetes

### 2.1 核心对象

| 对象 | 作用 | 关键点 |
| --- | --- | --- |
| Pod | 最小调度单元（共享网络命名空间） | 多容器 = 主容器 + Sidecar |
| Deployment | 无状态副本管理、滚动更新 | `maxSurge/maxUnavailable`、`progressDeadline` |
| StatefulSet | 有状态（稳定网络标识 + 顺序） | 配合 headless Service、PVC |
| DaemonSet | 每节点一个（日志/监控/网络插件） | 节点亲和与容忍 |
| Job / CronJob | 批处理/定时 | 重试策略、并发策略 |
| Service | 稳定访问入口（ClusterIP/NodePort/LB） | kube-proxy iptables/IPVS 或 Cilium eBPF |
| Ingress / Gateway API | L7 入口路由 | 替代方案：Mesh Gateway |
| ConfigMap / Secret | 配置与密钥 | Secret 需 etcd 加密 + RBAC 收紧 |
| HPA / VPA / KEDA | 自动伸缩 | HPA 基于指标，KEDA 基于事件源 |
| PDB | 自愿中断保护 | 发布/驱逐时的可用性底线 |
| NetworkPolicy | Pod 级网络策略 | 默认拒绝 + 白名单 |

### 2.2 调度与资源

- requests/limits：requests 决定调度，limits 决定 cgroup 上限；**Java 内存限制要留堆外空间**。
- QoS：Guaranteed（requests=limits）> Burstable > BestEffort；核心服务用 Guaranteed。
- 亲和性：`nodeAffinity`（节点选择）、`podAntiAffinity`（打散高可用）、拓扑分布约束（`topologySpreadConstraints`）。
- 污点/容忍：专用节点池（GPU、高内存）。
- 优先级与抢占：`PriorityClass` 保护核心服务。
- 中断：`spot` 节点用 `terminationGracePeriodSeconds` + 优雅退出 + PDB。

### 2.3 常用发布策略

| 策略 | 做法 | 回滚速度 |
| --- | --- | --- |
| RollingUpdate | 逐步替换（默认） | 中（重新滚动） |
| 蓝绿 | 双环境切换 Service selector | 秒级（切回） |
| 金丝雀 | 少量流量到新版本（Ingress/Mesh 权重） | 秒级 |
| 灰度（Header/用户） | 按规则分流 | 秒级 |

### 2.4 排障路径

```
kubectl get pod（状态） → describe（Events） → logs --previous
→ exec 进容器（网络/DNS/磁盘） → 节点层面（kubelet、磁盘压力、CNI）
常见：ImagePullBackOff / CrashLoopBackOff / OOMKilled / Pending(资源不足/亲和失败) / Evicted
```

DNS 排查：`nslookup kubernetes.default`、`/etc/resolv.conf` 的 `ndots`、CoreDNS 负载。

---

## 三、Service Mesh

- 数据面：Envoy（Sidecar 或 per-node DaemonSet / Sidecarless 的 Ambient 模式）。
- 控制面：Istiod（配置分发、证书签发）。
- 能力：mTLS、流量路由与灰度、超时重试、熔断、限流（本地/全局）、可观测（指标/追踪/日志）、授权策略。
- **Ambient / Sidecarless**（Istio Ambient、Cilium Mesh）：减少每 Pod 代理开销，是演进方向。

**成本提醒**：Mesh 每跳增加 ~0.5~2ms 与内存开销；配置爆炸（VirtualService 数量）会导致 xDS 推送慢。

---

## 四、Nginx 与代理

### 4.1 正向 vs 反向

| 类型 | 代理谁 | 场景 |
| --- | --- | --- |
| 正向代理 | 客户端（代表客户端出网） | 科学上网、企业出网审计、爬虫出口 |
| 反向代理 | 服务端（代表服务接收） | 负载均衡、TLS 终止、缓存、路由 |

### 4.2 Nginx 关键配置点

```nginx
upstream app { server 10.0.0.1:8080 max_fails=3 fail_timeout=10s; keepalive 64; }
server {
  listen 443 ssl http2;
  ssl_protocols TLSv1.2 TLSv1.3;
  gzip on; gzip_types text/css application/json application/javascript;
  location /api/ {
    proxy_pass http://app;
    proxy_http_version 1.1;
    proxy_set_header Connection "";
    proxy_connect_timeout 1s; proxy_read_timeout 30s;
    limit_req zone=api burst=200 nodelay;
  }
  location /ws/ { proxy_set_header Upgrade $http_upgrade; proxy_set_header Connection "upgrade"; proxy_read_timeout 3600s; }
}
```

常见问题：`worker_connections` 耗尽（长连接场景需调大 + `ulimit`）；`proxy_buffering` 导致流式输出卡顿（SSE/流式 LLM 要关闭）；upstream keepalive 未配置导致端口耗尽（TIME_WAIT）。

### 4.3 网关选型

| 网关 | 特点 | 适用 |
| --- | --- | --- |
| Nginx / OpenResty | 成熟、性能高、Lua 扩展 | 通用入口、静态+动态 |
| Kong | 插件生态丰富 | API 管理 |
| APISIX | 高性能、动态配置、国产社区活跃 | 云原生 API 网关 |
| Envoy | 可编程（xDS）、Mesh 数据面 | 服务网格、AI 网关扩展 |
| Spring Cloud Gateway | Java 生态、易扩展 | Java 微服务 |
| Higress | 基于 Envoy + Nginx Ingress，支持 AI 场景 | 云原生 + AI 网关 |

---

## 五、可观测与运维基线（云原生）

- 指标：Prometheus + Grafana（RED/USE 四象限）。
- 日志：Loki/ELK，结构化 JSON，TraceID 贯通。
- 追踪：OpenTelemetry Collector → Jaeger/Tempo。
- 告警：SLO 燃烧率告警优先于阈值告警。
- 成本：命名空间配额、闲置副本回收、节点池混部（在线+离线）。

---

## 六、架构判断

- 小团队不要自建 K8s 控制面（托管优先），但**必须懂**对象与排障。
- 服务 < 20 个时，Mesh 的收益通常小于成本。
- GPU 场景的 K8s 需要额外能力（Device Plugin、拓扑感知、Gang 调度），见 08 号文件。
- 一切"基础设施简化"的努力，都要先看**运维人力**是否是瓶颈。
