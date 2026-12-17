# 06 · 工作流、证据门控与 PR 评论

> 本文件解决"评审的过程纪律"：如何抑制噪声、如何处理大 diff、如何把结论发到 PR。

---

## 1. 完整工作流（与 SKILL §3 对应）

```
圈定变更集 → 懂意图 → 最小上下文 → 六轮 pass → 定级+证据门控+去重 → 四段式报告
```

每一步的落地命令见 SKILL §7.1。**默认单遍（single-pass）**；只有超大 diff 才 fan-out。

---

## 2. 证据分层与置信度

| 证据 | 定义 | 置信度带 | 可否自动修复 |
| --- | --- | --- | --- |
| `factual` | 静态可证：类型错误、nil 解引用、仓库已有测试/类型检查会失败 | 0.8–1.0 | 唯一可自动修复的层 |
| `behavioral` | 依赖运行时 / 输入，静态无法证明 | 0.5–0.8 | 只提议，不自动改 |
| `speculative` | 直觉、缺证据 | 0–0.5 | 不自动改；归入"待确认" |

**置信度 × 严重度门控**（决定上报方式）：

| 严重度 \ 置信度 | ≥0.8 | 0.5–0.8 | <0.5 |
| --- | --- | --- | --- |
| **P0 / P1** | 行内评论 | 行内评论 | 行内评论（仍上报） |
| **P2** | 行内评论 | 汇总说明 | 丢弃 / 待确认 |
| **P3** | 汇总说明 | 丢弃 | 丢弃 |

> 这是最大的降噪杠杆：绝大多数"AI reviewer 噪声"就是低置信度 nit 被当成行内阻断项发出去。

---

## 3. factual 与 behavioral 的边界（反例）

**声明**："这个 map 只增不删，会 OOM。"
- 看起来是 factual：代码分配 map、从不清理。
- 实际是 **behavioral**：增长取决于运行时用户输入量，静态代码证明不了。同样代码在低流量服务安全、峰值 unsafe。
- 定级：behavioral（0.5–0.8）。按"相似代码是否出过事故 / 多数 reviewer 是否认同风险"在带内取值。

**升级为 factual 的条件**（引用其一）：
- 仓库里 `file:line` 的测试在典型负载下证明了 OOM；
- 仓库的类型检查在 `file:line` 失败（附错误）；
- 提交 `<sha>` 专门为这个 bug 加了测试，无修复时失败。

**不算 factual**："我可以写个测试证明"、"在 100 req/s 跑 24 小时会 OOM"——这是假设，不是证据。

---

## 4. 去重与 fan-out（大 diff 才用）

### 4.1 去重指纹
以 `(file, line, 类别)` 为 key。碰撞时：
- 保留最高严重度；
- 置信度取平均，每个额外一致来源 +0.1（上限 1.0）；
- 合并描述，记录来源轮次。

### 4.2 fan-out 门槛
默认单遍。仅当 **>600 改动 LOC 或 >15 个文件**（或用户显式要求）才 fan-out——低于门槛，fan-out 只增加成本不提升精度。
每个维度一个 lane（correctness / security / perf / tests / design），各返回统一 findings 结构，再由编排层统一去重与门控。

---

## 5. PR 行内评论（按需）

仅当用户要求"发到 PR"时执行；评审本身默认只读输出报告。

**发布身份**：使用机器账号 / GitHub App，绝不用个人账号。发布前确认 `gh auth status` 通过，并设定 bot login 校验。

findings JSON（一行 = 一个行内线程）：
```json
[
  {"path":"src/api/upload.go","line":42,"severity":"P1",
   "title":"未 await 的写操作可能在崩溃时丢数据",
   "body":"`WriteFile` 是 fire-and-forget，错误被吞掉…",
   "suggestion":"  if err := os.WriteFile(dest, buf, 0644); err != nil { return err }"}
]
```

- `severity ∈ P0|P1|P2|P3`；不在 diff 内的行自动折进评论摘要，不会导致发布失败。
- 事件：`P0/P1` 未修 → `REQUEST_CHANGES`；确实干净 → `APPROVE`；否则 `COMMENT`。

**复审循环**：
1. 列出未解决线程 + 上次 baseline SHA；
2. `git diff <baseline>..HEAD` 只看增量；
3. 线程过期（`isOutdated`）→ 按当前行号重读代码，不要信旧行号；已修 → `reply` + `resolve`；仍在 → 保留并说明剩余差距；
4. 修复引入的新问题 → 收集成新 findings 再发一轮；
5. **只解决自己（bot）发的线程**，绝不 resolve 人工 reviewer 的线程。

---

## 6. 只读纪律

- 评审过程**不修改被审项目任何文件**。
- 不执行 install / build / test 的写操作；如需运行静态分析工具，只跑只读模式并保留原始输出。
- 报告产物写到 `<项目根>/.workbuddy/review/`（或用户指定位置），与被审代码隔离。
- 不 push、不 force、不改 main、不绕过人工合并前的最后一道审核。
