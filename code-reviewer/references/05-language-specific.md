# 05 · 语言专项清单

> 通用规则（`01`~`04`）**每次都跑**；本文件按改动文件的后缀加载对应小节，一次只读 1~2 个小节。

---

## Go（本仓库主语言，重点）

| 类别 | 危险信号 | 级别参考 |
| --- | --- | --- |
| 错误 | `_ = err` 或丢弃返回的 `error` | P1/P2 |
| 错误 | `if err != nil { return }` 后继续用可能无效的值 | P1 |
| 并发 | goroutine / 闭包捕获循环变量（Go < 1.22） | P1 |
| 并发 | `defer` 在循环内，堆积到函数返回才执行 | P1/P2 |
| 并发 | `map` 并发读写无锁 → fatal error | P0/P1 |
| 并发 | 接口持有 nil 指针：`var p *T=nil; var i I=p; i!=nil` 为 true | P1 |
| 并发 | context 未传递 / 未设超时 / 取消未生效 | P1/P2 |
| 资源 | `resp.Body` / 文件 / 连接未 `Close`，或不在 `defer` 中 | P1/P2 |
| 数值 | `time.Time` 时区处理、秒/毫秒混用；金额用 float64 | P1/P2 |
| 序列化 | json tag 变化破坏兼容；omitempty 语义 | P2 |
| 惯用 | error 不用 `%w` 包装导致链断裂；无意义的自定义 error | P3 |

**Go 特别注意**：
- `append` 到共享底层数组可能覆盖别名 slice 的数据。
- `select` 缺 `default` 导致阻塞；向已关闭 channel 写会 panic。
- `sync.Once` / `sync.WaitGroup` 误用；复制含锁的结构体。

---

## Java / Kotlin

- 资源未用 try-with-resources / `use`；`equals`/`hashCode` 不成对实现。
- 捕获并忽略 `Exception`；异常当控制流。
- 可变静态共享状态；线程不安全类型跨线程共享。
- Kotlin：可空类型 `!!` 强解包；`lateinit` 未初始化即访问。
- 时间用 `java.util.Date` / naive 本地时间而非 `java.time`。
- 金额用 `double` / `float` 而非 `BigDecimal`。

---

## TypeScript / JavaScript

- `==` vs `===`；`0`/`""`/`null` 的真值判断 bug。
- 漏 `await`（floating promise）；未处理的 rejection；本应 `Promise.all` 却在循环里串行 await。
- `any` 绕过类型系统；不安全断言 `as`。
- React：直接改 state（应不可变）；`useEffect` 依赖数组错误；`key` 用 index。
- `for...in` 遍历数组；`innerHTML` / `dangerouslySetInnerHTML` 的 XSS。
- 依赖数组缺项导致闭包持有旧值；副作用重复执行。

---

## Python

- 可变默认参数 `def f(x=[])`。
- 裸 `except:` 捕获一切（含 `KeyboardInterrupt`）；`except: pass`。
- `== None` / `== True` 应为 `is`。
- SQL 用 f-string / `%` 拼接；`eval`/`exec` 接输入。
- `yaml.load`（非 safe）/ `pickle` 处理不可信数据。
- 迭代时修改同一集合；全局可变状态。

---

## SQL / ORM 迁移

- 生产路径 `SELECT *`；`UPDATE`/`DELETE` 缺 `WHERE`。
- 新谓词 / 排序列缺索引；组合条件缺复合索引。
- 迁移不可逆 / 无回滚；不做现有数据兼容（默认值、NULL、大表锁）。
- 未参数化的动态 SQL（注入）。

---

## C / C++

- 手动内存管理：malloc/free、new/delete 不配对；double free / use-after-free。
- 数组越界、缓冲区溢出（`strcpy`/`sprintf`）。
- 指针算术与整数溢出；未初始化变量。
- 虚基类缺虚析构；异常跨 C API 边界。
- 整数符号 / 无符号混用比较。

---

## Rust

- 不该 `unwrap()` / `expect()` 的地方 panic；索引越界 panic。
- 锁的持有跨 `await`；死锁。
- `unsafe` 块的正确性论证缺失。
- `Rc`/`RefCell` 跨线程误用；迭代器失效。

---

## 其他（PHP / Ruby / C# / Swift / Dart）

按需自仓库同级其他 skill 或语言惯用清单补充；通用规则始终适用。
- C#：`IDisposable` 未 `using`；`async void`；`string` 比较 LINQ 语义差异。
- Ruby：`attr_accessor` 暴露可变状态；`eval` 接输入。
- PHP：`==` 松散比较；未参数化 PDO；`include` 用户可控路径。
- Swift：强制解包 `!`；`try!`；循环引用（closure 捕获 self）。
