# 02 · 安全审查（OWASP / CWE 归类）

> 安全 finding 尽量映射到 OWASP 类别与 CWE 编号，让结论进入公认的知识体系，而不是凭感觉。
> 原则：**假设一切跨信任边界的输入都是恶意的**——HTTP 参数、文件、环境变量、反序列化数据、其他租户的 DB 行、第三方回调。

---

## 1. 注入类（OWASP A03）

| 类型 | 危险信号 | CWE | 修复 |
| --- | --- | --- | --- |
| SQL 注入 | 字符串拼接 / fmt / f-string 构造查询 | CWE-89 | 参数化查询 / 预编译语句 |
| 命令注入 | 用户输入进 `system`/`exec`/`os.system` | CWE-78 | 白名单 + 参数数组，避免 shell |
| NoSQL 注入 | 用户控制查询对象 / 操作符 | CWE-943 | 字段白名单，类型校验 |
| 模板注入 | 用户输入拼进模板再渲染 | CWE-1336 | 上下文转义，沙箱 |
| 路径穿越 | 用户输入拼进文件路径 | CWE-22 | 规范化 + 限制在允许根目录内 |

**判定要点**：数据是否来自信任边界之外？是否未经参数化/白名单就进入解释器？

---

## 2. 访问控制（OWASP A01）

- 缺失鉴权：敏感路由 / 内部接口没有认证。
- IDOR：用对象 ID 直接操作，未校验归属。"我把 URL 里的 `id` 改成别人的"。
- 信任客户端传来的角色 / 权限标志 / 租户 ID。
- 水平越权与垂直越权都要看；角色变更后权限是否立即生效。

**判定要点**：这个资源的 owner 是谁？代码在哪里验证了"当前用户 = owner"？

---

## 3. 认证与会话（OWASP A07）

- 敏感路由缺认证；会话 cookie 缺 `HttpOnly`/`Secure`/`SameSite`。
- token / secret 用 `==` 比较（时序攻击）→ 用常量时间比较（`hmac.compare_digest` / `crypto/subtle`）。
- 弱口令策略、可预测的 token、JWT 不验签或接受 `alg:none`。

---

## 4. 密钥与敏感数据

- 硬编码密钥、口令、token、私钥（CWE-798）；提交 `.env`、凭证文件。
- 敏感信息进日志 / telemetry / 错误消息（CWE-532）。
- 日志里出现 PII、token、query string 里的密钥。

**红线**：diff 中出现形如密钥的字符串或凭证文件 → P0 候选，直到证伪（可能是测试假值，需核实）。

---

## 5. 反序列化与输入校验

- 对不可信数据用 `pickle` / `yaml.load`（非 safe）/ Java 原生反序列化 / `javascript:eval`（CWE-502）。
- 原型污染（JS）；批量赋值绑定了不该绑定的字段（CWE-915）。
- 信任外部输入的长度 / 类型 / 范围 / 格式（CWE-20）；缺图片类型与大小校验。
- 正则灾难性回溯（ReDoS，CWE-1333）。
- 无界的分配 / 解压（zip bomb）。

---

## 6. SSRF、XSS 与重定向（OWASP A03 / A10）

- SSRF：拉取用户可控 URL 而未对主机做白名单（CWE-918）；注意内网元数据地址。
- XSS：不可信数据未经转义进入 HTML；`innerHTML` / `dangerouslySetInnerHTML` 接非常量（CWE-79）。
- 开放重定向：redirect 目标来自用户参数且未校验。

---

## 7. 加密与传输（OWASP A02）

- 口令用 MD5 / SHA1 → 用 bcrypt / argon2 / scrypt（CWE-327）。
- ECB 模式、固定 IV、可预测随机数用于 token（CWE-329 / CWE-330）。
- 关闭 TLS 校验（`verify=False`、`InsecureSkipVerify: true`）（CWE-295）。
- 弱随机数做安全用途（用 crypto/rand 而非 math/rand）。

---

## 8. 组件与配置

- 引入有已知 CVE 的依赖版本；锁文件被降级。
- 过宽的 CORS（`Access-Control-Allow-Origin: *` 配凭证）、过松 CSP。
- 目录浏览、调试端点 / pprof 暴露到生产。
- 依赖混淆、未固定版本的公共包。

---

## 9. 安全 finding 定级

```
可被直接利用导致数据泄露/拖库/提权/远程执行  → P0
真实条件下可绕过鉴权/越权                    → P0/P1
密钥硬编码/进日志                            → P0
缺输入校验但需特定条件利用                    → P1/P2
过宽 CORS、弱口令策略等配置问题               → P2
```

**报告要求**：每条安全 finding 标注 OWASP 类别 / CWE 编号（若适用）、攻击路径、修复。
拿不准是否可利用时标 `Possible:` 并写"如何验证"，不要直接判 P0。
