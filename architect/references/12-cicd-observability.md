# 12 · CI/CD · 发布 · 可观测性

---

## 一、CI/CD 流水线设计

### 1.1 标准阶段

```
提交 → 静态检查(格式化/lint/SAST) → 单测(覆盖率门槛) → 构建(镜像/制品)
→ 依赖与镜像扫描 → 契约测试 → 集成测试(Testcontainers/环境) → 推送制品库
→ 部署 dev(自动) → 部署 staging(自动) → 生产(审批 + 灰度) → 验证 → 观测
```

### 1.2 关键要求

- **10 分钟原则**：从提交到可部署 < 10~15 分钟，否则开发者会绕过流程。
- **构建一次，多处部署**：同一镜像/制品贯穿所有环境（禁止环境差异构建）。
- **制品库**：镜像仓库（Harbor/ECR）+ 依赖仓库（Maven/Nexus）+ 版本不可变（digest/tag 不可覆盖）。
- **环境一致性**：基础设施即代码（Terraform/Pulumi），配置外置（ConfigMap/配置中心）。
- **质量门禁**：覆盖率下降阻断、SAST 高危阻断、licence 合规检查。
- **缓存与并行**：依赖缓存、测试分片并行、增量构建。

### 1.3 工具链参考

| 环节 | 常见选择 |
| --- | --- |
| CI | GitLab CI、GitHub Actions、Jenkins、Tekton、Argo Workflows |
| CD | Argo CD（GitOps）、Flux、Spinnaker、KubeVela |
| 构建 | Docker/BuildKit、Kaniko、Buildpacks、Bazel |
| 制品 | Harbor、Nexus、Artifactory |
| IaC | Terraform、Pulumi、Crossplane |
| 质量 | SonarQube、Trivy、CodeQL、Semgrep |

---

## 二、发布策略

| 策略 | 原理 | 优点 | 风险 |
| --- | --- | --- | --- |
| 滚动更新 | 逐步替换实例 | 资源省 | 混版本期间兼容性 |
| 蓝绿 | 双环境切换 | 回滚秒级 | 双倍资源 |
| 金丝雀 | 少量流量验证 | 影响面小 | 需要有指标判断能力 |
| 灰度（用户/地域/Header） | 规则分流 | 精准 | 分支逻辑复杂 |
| Feature Flag | 代码内置开关 | 发布与上线解耦 | 开关债务（要清理） |
| 影子流量（Shadow） | 复制流量到新版本只观察 | 零风险验证 | 写操作要隔离 |

**发布红线**：可回滚（镜像/配置/DB 变更均可逆）、可观测（关键指标对比）、可熔断（异常自动停止放量）、有窗口（避开业务高峰）。

**数据库变更**：向后兼容的扩缩容（先加列 → 双写 → 迁移 → 切读 → 删旧列）；大表 DDL 用 gh-ost/pt-osc；**禁止破坏性变更与代码同版本上线**。

---

## 三、可观测性

### 3.1 三支柱

| 支柱 | 内容 | 常用 |
| --- | --- | --- |
| Metrics | 聚合数值（QPS、RT、错误率、饱和度） | Prometheus + Grafana |
| Logging | 事件明细（结构化、可检索） | Loki / ELK |
| Tracing | 请求全链路（TraceID、span 耗时） | OpenTelemetry + Jaeger/Tempo |

### 3.2 指标方法论

- **RED**（服务）：Rate、Errors、Duration。
- **USE**（资源）：Utilization、Saturation、Errors。
- **四大黄金信号**（Google SRE）：延迟、流量、错误、饱和度。

### 3.3 SLI / SLO / 错误预算

```
SLI：可用性 = 成功请求数 / 总请求数（按 1min 粒度）
SLO：30 天滚动可用性 ≥ 99.9%
错误预算：0.1% × 总请求；燃烧率 > 14.4 触发告警（1h 烧完 2%）
```

- 错误预算耗尽 → 冻结发布、优先修稳定性。这是**用数据做取舍**的核心机制。
- 告警要"可行动"：每条告警对应一个 runbook；避免无 owner 的告警。

### 3.4 日志规范

- 结构化 JSON，固定字段：`timestamp, level, service, traceId, spanId, userId, duration, error.code`。
- 分级：ERROR 需可行动；WARN 表示降级；INFO 记录关键业务事件；DEBUG 生产默认关闭。
- 采样：高频日志采样；链路追踪按比例采样（错误全采）。
- 敏感信息脱敏（手机、身份证、token）。
- 保留与成本：热数据 7~30 天，冷数据归档。

### 3.5 分布式追踪要点

- 上下文传播：HTTP header（`traceparent`）、MQ header、gRPC metadata、异步线程池（需手动透传）。
- 采样策略：头部采样（head-based）+ 尾部采样（tail-based，保留慢/错请求）。
- 与日志关联：日志打 traceId，从 trace 跳日志。
- 成本：span 数量爆炸 → 只对关键链路全采样。

---

## 四、SRE 实践

- **On-call**：轮值、升级路径、值班手册、复盘机制（无责复盘 blameless postmortem）。
- **变更管理**：所有变更可追溯，高风险变更需评审与窗口。
- **预案与演练**：定期故障演练（依赖超时、主从切换、机房断网），验证预案有效。
- **容量评审**：季度容量规划，大促前压测与扩容。
- **事故分级**：P0（全站不可用）→ P3；每级对应响应时间、通报范围、复盘要求。

---

## 五、DevOps 成熟度自检

- [ ] 从提交到生产需要多少次人工操作？（目标：1 次审批）
- [ ] 回滚需要多久？（目标：< 5 分钟）
- [ ] 是否所有服务都有统一的可观测接入？
- [ ] 是否有 SLO？告警是否与 SLO 绑定？
- [ ] 数据库变更是否纳入流水线（可回滚）？
- [ ] 环境差异是否通过 IaC 消除？
- [ ] 事故复盘是否产出了可执行的改进项并跟踪闭环？
