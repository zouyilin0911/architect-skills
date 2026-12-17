# 16 · 架构图与交付规范（Mermaid + HTML）

---

## 一、绘图原则

1. **一张图只表达一个观点**。超过 15 个节点就该拆图。
2. **层次化**：上下文 → 容器 → 组件 → 部署 → 时序。不要一张图塞下所有细节。
3. **命名统一**：`服务名（角色）`，如 `order-service（订单服务）`；外部系统标注 `[外部]`。
4. **连线必标**：方向 + 协议/语义（`gRPC`、`HTTP/JSON`、`异步事件`、`JDBC`）。
5. **语义配色**（深浅主题都可读）：
   - 入口/客户端：`#4C78A8`（蓝）
   - 应用服务：`#3E9C8F`（青）
   - 存储：`#8464A8`（紫）
   - 异步/消息：`#D68C45`（橙）
   - 外部系统：`#8C8C8C`（灰）
   - 风险/瓶颈：`#C4554D`（红）
6. **留图例**：颜色含义写进图注或 HTML 图例区。
7. **可维护**：图源与文档同库（Markdown/Mermaid），不要只留导出图片。

---

## 二、C4 模型与出图顺序

| 层级 | 内容 | 读者 |
| --- | --- | --- |
| L1 系统上下文 | 系统 + 用户 + 外部系统 | 业务方、管理层 |
| L2 容器 | 服务/应用/存储/中间件（部署单元） | 研发、运维 |
| L3 组件 | 单个容器内部的模块与职责 | 开发 |
| L4 代码 | 类图（通常省略） | 开发 |
| 补充 | 时序图、部署图、状态机、ER | 按需 |

---

## 三、Mermaid 语法要点

### 3.1 通用

```mermaid
%%{init: {"theme":"base","themeVariables":{"fontSize":"14px","primaryColor":"#EAF2FB","primaryBorderColor":"#4C78A8","lineColor":"#6B7785"}}}%%
flowchart LR
  A["客户端"] -->|HTTPS| B["API 网关"]
```

- 节点 ID 用英文/拼音（避免特殊字符），**显示名放引号里**。
- 连线标签用 `-->|文字|`；不要用中文括号在 ID 内。
- 子图 `subgraph` 用来表达边界（VPC、域、层）。
- 换行显示用 `<br/>`。
- 避开 `end`、`graph`、`class` 等保留字作为节点 ID。
- Mermaid 版本差异大：**目标是 10.x/11.x 语法**；复杂特性（如 `mindmap`、`timeline`）注意兼容性。

### 3.2 系统上下文（C4-L1）

```mermaid
flowchart TB
  U["用户<br/>Web/App"] -->|HTTPS| S["[[系统] 电商平台]"]
  A["运营后台"] -->|HTTPS| S
  S -->|支付 API| P["[外部] 支付网关"]
  S -->|短信 API| M["[外部] 短信服务"]
  S -->|物流查询| L["[外部] 物流平台"]
  classDef sys fill:#EAF2FB,stroke:#4C78A8,stroke-width:2px
  classDef ext fill:#F0F0F0,stroke:#8C8C8C,stroke-dasharray:4 3
  class S sys
  class P,M,L ext
```

### 3.3 容器图（C4-L2）

```mermaid
flowchart TB
  subgraph 接入层
    GW["API 网关<br/>Nginx/APISIX"]
  end
  subgraph 应用层
    OS["order-service<br/>订单"]
    IS["inventory-service<br/>库存"]
    PS["pay-service<br/>支付"]
  end
  subgraph 数据层
    DB[("MySQL<br/>订单库")]
    R[("Redis<br/>缓存")]
    MQ[["RocketMQ<br/>事件总线"]]
    ES[("Elasticsearch<br/>检索")]
  end
  GW -->|HTTP| OS
  OS -->|gRPC| IS
  OS -->|gRPC| PS
  OS -->|JDBC| DB
  OS -->|读写| R
  OS -->|事务消息| MQ
  MQ -->|订阅| IS
  OS -->|binlog| ES
  classDef entry fill:#EAF2FB,stroke:#4C78A8
  classDef svc fill:#E6F4F1,stroke:#3E9C8F
  classDef store fill:#F1EBF7,stroke:#8464A8
  classDef mq fill:#FBF0E4,stroke:#D68C45
  class GW entry
  class OS,IS,PS svc
  class DB,R,ES store
  class MQ mq
```

### 3.4 关键链路时序

```mermaid
sequenceDiagram
  autonumber
  participant C as 客户端
  participant G as 网关
  participant O as order-service
  participant I as inventory-service
  participant M as RocketMQ
  participant P as pay-service
  C->>G: POST /orders
  G->>O: 创建订单（幂等键）
  O->>I: 预占库存（Try）
  alt 库存不足
    I-->>O: 失败
    O-->>C: 400 库存不足
  else 成功
    I-->>O: 预占成功
    O->>O: 落库 + 写本地消息表
    O-->>C: 202 待支付
    O->>M: 投递 OrderCreated
    M->>P: 消费事件，拉起支付
  end
```

### 3.5 部署图

```mermaid
flowchart TB
  subgraph 阿里云 VPC
    subgraph 可用区 A
      LB1["SLB"] --> K8sA["K8s 集群"]
    end
    subgraph 可用区 B
      LB2["SLB"] --> K8sB["K8s 集群"]
    end
    K8sA --> RDS[("RDS 主")]
    K8sA -.同步复制.-> RDS2[("RDS 备")]
    K8sB --> RDS2
    K8sA --> Redis[("Redis 集群")]
    K8sB --> Redis
  end
  CDN["CDN"] --> LB1
```

### 3.6 状态机 / ER / 甘特

```mermaid
stateDiagram-v2
  [*] --> 待支付
  待支付 --> 已支付: 支付成功
  待支付 --> 已取消: 超时/取消
  已支付 --> 已发货: 履约
  已发货 --> 已完成: 确认收货
  已支付 --> 退款中: 申请退款
  退款中 --> 已退款: 退款成功
```

```mermaid
erDiagram
  ORDER ||--o{ ORDER_ITEM : 包含
  ORDER ||--|| PAYMENT : 对应
  ORDER {
    bigint id PK
    string order_no UK
    bigint user_id
    int status
    decimal amount
    datetime created_at
  }
```

```mermaid
gantt
  title 里程碑
  dateFormat YYYY-MM-DD
  section M0 骨架
  基础设施与 CI/CD :a1, 2025-01-01, 10d
  section M1 核心链路
  订单/库存/支付 :a2, after a1, 25d
  section M2 稳定性
  压测与容灾 :a3, after a2, 15d
```

---

## 四、Mermaid 常见坑

| 问题 | 处理 |
| --- | --- |
| 渲染报错（Syntax error） | 检查中文括号/引号、节点 ID 保留字、`end`、未闭合 `subgraph` |
| 线条交叉混乱 | 改 `LR` 布局、减少跨层连线、拆图 |
| 子图内节点不显示 | 子图名含特殊字符；改用引号包裹 |
| 主题在暗色背景不可读 | 显式 `themeVariables` 指定颜色，不要依赖默认主题 |
| 字体缺失中文 | HTML 中指定 `font-family: "Microsoft YaHei", "PingFang SC", sans-serif` |
| 大图截断 | 拆成多张，或用 HTML 容器 `overflow:auto` |

---

## 五、HTML 终版交付规范

**为什么用 HTML**：单文件、可离线、可打印 PDF、可交互（折叠/目录/搜索）、版本易管理。

### 5.1 结构

```
<!doctype html>
<html lang="zh-CN">
<head>
  meta charset / viewport / title
  <style> 设计令牌 + 排版 + 组件（卡片/表/图/标注/TOC） </style>
</head>
<body>
  <header> 标题 / 副标题 / 版本 / 日期 / 作者 </header>
  <nav> 侧边目录（锚点） </nav>
  <main>
    <section id="summary"> 摘要（BLUF，5 条以内） </section>
    <section id="goals"> 目标 / 非目标 / 约束 / 假设 </section>
    <section id="capacity"> 容量估算 </section>
    <section id="domain"> 领域与边界 </section>
    <section id="logical"> 逻辑架构（C4-L1/L2 图） </section>
    <section id="deploy"> 部署架构 </section>
    <section id="data"> 数据架构与一致性 </section>
    <section id="flow"> 关键链路时序 </section>
    <section id="decisions"> 选型决策表 + ADR </section>
    <section id="reliability"> 可用性 / 容灾 / 降级 </section>
    <section id="security"> 安全 </section>
    <section id="ops"> 可观测性与运维 </section>
    <section id="plan"> 组件拆分 / 里程碑 / 分工 </section>
    <section id="risks"> 风险与未决项 </section>
  </main>
  <script type="module"> mermaid 初始化 + 渲染 + 交互 </script>
</body>
```

### 5.2 视觉规范

- 字体：`-apple-system, "Segoe UI", "Microsoft YaHei", "PingFang SC", sans-serif`；正文 15~16px，行高 1.75。
- 版心：最大宽度 1100px，居中；打印时 A4（`@media print` 隐藏导航、避免图表分页）。
- 配色：一个主色 + 中性灰阶；语义色仅用于标注（风险红、成功绿、警示橙）。
- 组件：结论卡片（左侧色条）、决策表（斑马纹 + 表头固定）、图框（浅底 + 圆角 + 图注）、标签徽章（P0/P1、状态）。
- 层级清晰：一级标题带编号，图表统一 `图 x-y 标题` 编号 + 图注说明。
- 严禁：花哨渐变、动画干扰阅读、无意义的图标堆砌。

### 5.3 技术要求

- 单文件、无构建；Mermaid 用 CDN（`https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.esm.min.mjs`），并写降级提示（无网时显示代码块）。
- 目录：锚点 + `scroll-behavior: smooth` + 当前章节高亮（可选 IntersectionObserver）。
- 打印：`@media print` 处理分页与颜色（`-webkit-print-color-adjust: exact`）。
- 可访问性：语义标签、`alt`/`aria-label`、对比度 ≥ 4.5:1。
- 版本信息：页脚注明版本号、日期、变更记录。

**模板文件**：`templates/architecture-proposal.html`（可直接复制改名使用）。

---

## 六、文档配套

- Markdown 版方案（进 Git，便于 diff 与评审）
- HTML 版方案（对外交付、评审会投屏、打印）
- 图源（Mermaid 代码块，内嵌在 Markdown/HTML 中，不在外部截图）
- ADR 集合（`docs/adr/ADR-00x-*.md`）
- 变更记录（版本 / 日期 / 修改人 / 摘要）
