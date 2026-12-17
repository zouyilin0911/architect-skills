# 架构师技能（architect）

一个面向**系统设计与架构决策**的 Agent 技能包。核心不是罗列知识，而是教模型"在约束下做取舍"：
先量化，再选型，再画图，最后拆分与交付。

## 目录

```
architect/
├── SKILL.md                         # 入口：人设、工作流、质量红线、知识索引
├── references/                      # 知识列表（按需加载，不要一次全读）
│   ├── 00-knowledge-map.md          # 全景、能力分级、场景跳转、量化常识、题库
│   ├── 01-high-concurrency-distributed.md
│   ├── 02-availability-cache-consistency.md
│   ├── 03-databases.md
│   ├── 04-big-data.md
│   ├── 05-os-network.md
│   ├── 06-auth-security.md
│   ├── 07-languages.md
│   ├── 08-llm-inference.md          # KV Cache / 量化 / GPU 调度 / AI 网关(AIBrix)
│   ├── 09-messaging.md
│   ├── 10-cloudnative.md
│   ├── 11-algorithms-graph.md
│   ├── 12-cicd-observability.md
│   ├── 13-benchmark-eval.md
│   ├── 14-architecture-methods.md   # DDD / 分层 / 六边形 / 架构风格 / ATAM
│   ├── 15-tech-selection.md         # 加权决策矩阵、标准答案、引入门槛
│   ├── 16-diagram-mermaid-html.md   # C4 + Mermaid 模板 + HTML 交付规范
│   ├── 17-work-breakdown.md         # 组件拆分 / WBS / 里程碑 / 团队拓扑
│   └── 18-ai-era-scheduling.md       # AI 双速工期：编码 ÷3~4、验证调优不压缩
└── templates/
    ├── architecture-proposal.html   # 单文件 HTML 架构方案终版模板（Mermaid + 打印适配）
    ├── adr.md                       # 架构决策记录模板
    └── checklist.md                 # 30 项架构评审自检清单
```

## 安装位置

- 用户级（全局可用）：`~/.dsh/skills/architect/`（Windows: `C:\Users\<you>\.dsh\skills\architect\`）
- 项目级：`<project>/.dsh/skills/architect/`

放入后在 DSH GUI 的「设置 → 技能」中可见并启用。

## 触发方式

会话说"设计一个 XX 系统 / 评审这个架构 / 选 Kafka 还是 RocketMQ / 画架构图 / 拆任务 / 出一版架构方案"时自动匹配；
也可手动 `skill architect` 加载。

## 设计取舍

- **渐进披露**：SKILL.md 只放路由与规范，知识放 references，避免一次注入几万字。
- **可执行**：每个主题都给判断标准、决策矩阵、检查清单，而不是术语解释。
- **可交付**：图用 Mermaid（可版本化、可渲染），终版用单文件 HTML（可投屏、可打印）。
