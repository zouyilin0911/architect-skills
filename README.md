# 架构团队技能包（7 个角色）

面向 AI Agent（DeepSeek Harness / DSH）的**架构与交付技能包**：一套共享知识库 + 七种角色的视角分工。
目标不是"知识问答"，而是让模型在不同立场下给出**可执行、有取舍、能落地、能拍板、经得起验证**的结论。

> 一句话区别：
> **中立版**说"合理的架构长什么样"；**激进派**说"上限能到哪，先花 1 天做个 Demo 证一下"；
> **稳健派**说"最少要什么才不出事，以及怎么回滚"；**前端工程师**说"这个页面能不能用、快不快"；
> **质量工程师**说"哪些风险被证明可控、能不能发"；**代码评审员**说"这份改动有哪些会合并进去的缺陷、怎么改"；**技术负责人（Team Leader）**说"值不值、先做哪个、谁负责"——看重价值证据但不替财务审预算。

---

## 七个角色

| | 技能 | 立场 | 默认结论 | 第一动作 | 标准交付物 |
| --- | --- | --- | --- | --- | --- |
| 中立总版 | `architect` | 约束驱动的基线方案 | 有条件成立 | 量化约束与量级 | 架构方案 + 容量估算 + 决策矩阵 + HTML 终版 |
| 激进派 | `architect-radical` | 0→1 探索、抢窗口 | **待定**（附实验与决断日） | 做 Demo / Spike | 一页纸假设 + 1 天 Demo 计划 + Spike 结论 |
| 稳健派 | `architect-conservative` | 核心链路、存量、合规 | **确定**（附证据与回滚） | 变更影响评估 | 影响评估 + 回滚剧本 + 风险登记册 |
| 前端/客户端 | `frontend-engineer` | 实现者：能用→好用→好改 | 给可验收的实现方案 | 理交互与数据契约 | 页面技术方案 + 性能预算 + 四态/验收清单 |
| 质量工程师 | `quality-engineer` | 独立验证者、风险守门人 | 有证据才放行 | 列风险清单 | 测试计划 + 缺陷报告 + 发布准入结论 + 质量看板 |
| 代码评审员 | `code-reviewer` | 代码守门人：只评变更集、证据绑定 | 四选一结论（通过/附意见/要求修改/阻断） | 圈定 diff 并读意图 | 评审报告（严重度分级 + 触发条件 + 可落地修复） |
| 技术负责人 | `boss-reviewer` | Team Leader：价值/优先级/风险/组织（不审预算、不算钱） | 五种决议之一 | 五问（问题/价值/时间/最坏/责任） | 一页纸决议 + 三档方案对比 |

### 协作方式

1. **单角色**：按当前问题选一个，直接用。
2. **上下限对照**：激进版给上限、稳健版给下限，交集先落地。
3. **差分评审**（推荐）：两版各出一份 → 列**分歧清单** → 每条分歧变成一道待验证问题 → 用激进派的 Demo 回答 → 结论回写中立版。分歧不是错误，是信息。
4. **全链路**：技术负责人定"做不做、先做哪个" → 架构师定"怎么建" → 前端定"怎么交付" → 代码评审员查"代码有没有缺陷" → 质量工程师定"能不能发" → 稳健派兜"出事了怎么退"。

---

## 目录结构

```
architect-skills/
├── architect/                       # 中立总版（共享知识库在这里）
│   ├── SKILL.md
│   ├── README.md
│   ├── references/                  # 18 篇知识列表（按需加载）
│   │   ├── 00-knowledge-map.md      # 全景 / 能力分级 / 场景跳转 / 量化常识 / 题库
│   │   ├── 01-high-concurrency-distributed.md
│   │   ├── 02-availability-cache-consistency.md
│   │   ├── 03-databases.md
│   │   ├── 04-big-data.md
│   │   ├── 05-os-network.md
│   │   ├── 06-auth-security.md
│   │   ├── 07-languages.md
│   │   ├── 08-llm-inference.md      # KV Cache / 量化 / GPU 调度 / AI 网关(AIBrix)
│   │   ├── 09-messaging.md
│   │   ├── 10-cloudnative.md
│   │   ├── 11-algorithms-graph.md
│   │   ├── 12-cicd-observability.md
│   │   ├── 13-benchmark-eval.md
│   │   ├── 14-architecture-methods.md
│   │   ├── 15-tech-selection.md
│   │   ├── 16-diagram-mermaid-html.md
│   │   ├── 17-work-breakdown.md
│   │   └── 18-ai-era-scheduling.md   # AI 双速工期：编码 ÷3~4、验证调优不压缩
│   └── templates/
│       ├── architecture-proposal.html   # 单文件 HTML 架构方案（Mermaid + 打印适配）
│       ├── adr.md                       # 架构决策记录
│       └── checklist.md                 # 30 项评审清单
├── architect-radical/
│   ├── SKILL.md
│   └── templates/demo-proposal.md       # 一页纸 Demo 提案 / Spike 报告
├── architect-conservative/
│   ├── SKILL.md
│   └── templates/change-impact.md       # 变更影响评估 + 回滚剧本
├── frontend-engineer/
│   ├── SKILL.md
│   ├── references/
│   │   ├── 01-web-frontend.md           # 渲染模式/构建/状态/长列表/实时通信/a11y/监控
│   │   └── 02-mobile-desktop.md         # iOS/Android/Flutter/RN/鸿蒙/小程序/Electron/Tauri
│   └── templates/page-spec.md           # 页面/功能技术方案（含性能预算与验收）
├── quality-engineer/
│   ├── SKILL.md
│   ├── references/
│   │   ├── 01-test-design-and-automation.md   # 8 种设计方法/并发幂等/自动化/数据管理/CI
│   │   └── 02-quality-gates-and-metrics.md    # 门禁/准入/缺陷分级/逃逸分析/度量
│   └── templates/
│       ├── test-plan.md                 # 测试计划（风险清单 + 退出标准）
│       └── bug-report.md                # 缺陷报告（可复现 + 证据 + 结论）
├── code-reviewer/
│   ├── SKILL.md
│   ├── references/
│   │   ├── 00-knowledge-map.md              # 全景 / 能力分级 / 严重度速查 / 反幻觉题库
│   │   ├── 01-correctness-concurrency.md    # 边界/空值/错误路径/并发/跨文件不变量
│   │   ├── 02-security.md                   # OWASP/CWE、注入、越权、密钥、SSRF
│   │   ├── 03-performance-resources.md      # N+1、O(n²)、无界增长、资源泄漏
│   │   ├── 04-design-tests-maintainability.md # API 兼容、契约、测试、代码异味
│   │   ├── 05-language-specific.md          # Go/Java/JS-TS/Python/SQL/C-C++/Rust 专项
│   │   ├── 06-workflow-and-evidence.md      # diff 工作流、证据分层与置信度门控、PR 评论
│   │   └── 07-ai-coding-antipatterns.md     # 过度校验/过早抽象/调用适配断层/重复新造
│   └── templates/
│       └── review-report.md                 # 评审报告（结论 + findings + 触发条件 + 修复）
└── boss-reviewer/
    ├── SKILL.md
    └── templates/decision-one-pager.md  # 一页纸评审决议（五问 + 三档方案 + 里程碑）
```

**共享知识库说明**：激进版、稳健版、前端版、质量版通过 `../architect/references/` 或自身 references 引用知识，避免重复。
因此所有目录必须**同级安装**；只装一个角色时，SKILL.md 会提示按内置原则独立工作（功能可用，知识细节略少）。

---

## 安装

### 方式一：脚本（推荐）

```powershell
# Windows PowerShell（建议 pwsh 7；5.1 下提示信息为英文，不影响功能）
.\install.ps1              # 安装到 ~/.dsh/skills
.\install.ps1 -Force       # 覆盖已存在版本
```

```bash
# macOS / Linux
./install.sh              # 安装到 ~/.dsh/skills
./install.sh --force
```

### 方式二：手动复制

把七个目录（`architect`、`architect-radical`、`architect-conservative`、`frontend-engineer`、`quality-engineer`、`code-reviewer`、`boss-reviewer`）一起复制到：

- 用户级（全局可用）：`~/.dsh/skills/`（Windows：`C:\Users\<you>\.dsh\skills\`）
- 项目级（仅当前项目）：`<project>/.dsh/skills/`

安装后在 DSH GUI「设置 → 技能」中可见，可按需启用/禁用。

---

## 使用

对话里直接描述任务即可自动匹配；也可显式加载：

```
skill architect                  # 我要一个中立基线方案
skill architect-radical          # 我要探索，先验证
skill architect-conservative     # 我要稳，别出事
skill frontend-engineer          # 做页面/客户端、性能与兼容
skill quality-engineer           # 怎么测、测到什么程度、能不能发
skill code-reviewer              # review 这个 PR/diff、合并前查缺陷
skill boss-reviewer              # 定方案优先级、值不值得做、写给团队看
```

### 触发示例

| 你说 | 谁会接 |
| --- | --- |
| "设计一个能扛 10 万 QPS 的秒杀系统" | `architect` |
| "这个架构有什么问题" | `architect`（评审路径 + 30 项清单） |
| "我想试试 AI 网关 + 多模型路由，值不值得" | `architect-radical`（假设 + Demo + 阈值） |
| "订单表拆库的风险怎么控" | `architect-conservative`（影响评估 + 分批 + 回滚） |
| "做一个订单列表页，首屏太慢" | `frontend-engineer`（四态 + 性能预算 + 方案） |
| "这个需求怎么测，什么时候能发" | `quality-engineer`（风险清单 + 分层 + 退出标准） |
| "E2E 老挂、自动化维护成本高" | `quality-engineer`（分层 + flaky 治理） |
| "线上出了个重复扣款，怎么复盘" | `quality-engineer`（逃逸分析 + 门禁补强） |
| "帮我 review 这个 PR / 这段 diff" | `code-reviewer`（严重度分级 + 触发条件 + 修复） |
| "合并前看看有没有 bug / 安全问题" | `code-reviewer`（六轮 pass + 红线快扫 + 结论） |
| "贴段代码，帮我看看哪里会出问题" | `code-reviewer`（正确性优先 + 证据绑定） |
| "这个方案值不值得做、先做哪个" | `boss-reviewer`（一页纸决议 + 三档方案，价值用证据不折钱） |
| "激进和保守各出一版，我要看分歧" | 两个都接，做差分评审 |

---

## 设计原则

1. **渐进披露**：SKILL.md 只放路由与规范，知识放 `references/`，模型按任务只读 1~3 篇，避免一次注入数万字。
2. **角色差异落到动作上**：不是换个口吻，而是第一动作、默认结论、失败处理、交付物都不同。
3. **可执行而非可背诵**：每个主题给判断标准、决策矩阵、检查清单、失败案例，而不是名词解释。
4. **可交付**：图用 Mermaid（可版本化、可渲染），终版用单文件 HTML（可投屏、可打印 PDF）。
5. **可证伪**：激进派的结论带阈值与决断日；稳健派的变更带回滚与验证；质量工程师的结论带证据；技术负责人的决议带止损线。
6. **AI 双速工期**：编码/脚本/文档走快车道（1 天≈传统 3~4 天），联调/验证/调优/灰度观察走慢车道（不压缩）；里程碑按验证节点而非"开发完成"定义。统一口径见 `architect/references/18-ai-era-scheduling.md`。

---

## 维护

- 知识更新：只改 `architect/references/*.md`，架构三态自动受益；前端/质量专有知识放各自 `references/`。
- 新增角色（如"成本架构师""安全评审""SRE 值班"）：新建同级目录 + SKILL.md（frontmatter `name` 必须与目录名一致），`description` 写清"何时用 / 何时不用"。
- 校验：所有 `references/`、`templates/` 引用要能解析；Mermaid 用 10.x/11.x 语法；HTML 模板保持单文件、可离线打开。
- 安装脚本的 `skills` / `SKILLS` 数组需同步新增目录。

---

## 许可

MIT，见 [LICENSE](LICENSE)。
