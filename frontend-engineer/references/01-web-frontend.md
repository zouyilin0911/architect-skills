# 01 · Web 前端深度参考

---

## 一、渲染模式

| 模式 | 首屏 | SEO | 服务器成本 | 适用 |
| --- | --- | --- | --- | --- |
| CSR（纯客户端） | 慢（等 JS） | 弱 | 低 | 中后台、登录后应用 |
| SSR（服务端渲染） | 快 | 好 | 中 | 电商详情、内容页 |
| SSG（静态生成） | 最快 | 好 | 最低（CDN） | 博客、文档、营销页 |
| ISR（增量静态） | 快 | 好 | 低 | 内容更新但整体静态 |
| Streaming SSR | 渐进可见 | 好 | 中 | 大页面、慢数据源 |
| RSC（React Server Components） | 少 JS、按需 | 好 | 中 | Next.js App Router 体系 |
| 岛屿架构（Astro） | 极少 JS | 好 | 低 | 内容站 + 局部交互 |

**判断**：**内容是否需要被搜索到、首屏是否关乎转化** → 决定要不要 SSR/SSG。中后台一律 CSR（省心）。

**SSR 的代价**：Node 服务运维、水合（hydration）不一致风险（`Date.now()`/随机数/浏览器 API 在服务端不可用）、缓存与个性化冲突。规避：只在服务端渲染必要数据、客户端二次校验、`suppressHydrationWarning` 慎用。

**水合不匹配的常见原因**：服务端与客户端渲染结果不同（时间、随机数、`window` 判断、locale、用户态）。排查：对比 SSR HTML 与客户端首次 render 的 DOM。

---

## 二、构建与产物

### 2.1 构建工具

| 工具 | 特点 |
| --- | --- |
| Vite | 开发快（esbuild + ESM），生产用 Rollup；生态成熟，默认首选 |
| webpack | 插件生态最全，配置复杂，老项目多 |
| Rspack | Rust 实现，兼容 webpack 配置，构建快 |
| Turbopack | Next.js 体系，增量快 |
| esbuild | 极快，可作底层打包 |

### 2.2 产物优化清单

- 路由级 code splitting（`React.lazy` / 动态 import）
- 第三方库按需（`babel-plugin-import` / 具名导入）；用 `bundle-analyzer` 找体积大头
- 现代语法输出 + legacy 单独构建（`@vitejs/plugin-legacy`），避免全量 polyfill
- 压缩：Terser/esbuild minify；CSS 压缩；gzip/brotli（CDN 层开启）
- 拆包策略：vendor / runtime / 业务 chunk；长期缓存（内容 hash）
- 资源内联阈值（小图 base64 有收益上限，别滥用）
- 移除生产环境 dev 代码（`process.env.NODE_ENV`、`devtools`）

### 2.3 缓存策略

```
index.html       → no-cache（或极短缓存）+ ETag
/assets/*.[hash] → immutable, max-age=31536000
/api/*           → 按业务设置 Cache-Control / SWR
Service Worker   → 版本化缓存，激活时清理旧版本
```

**要点**：HTML 不缓存，静态资源长缓存 + hash；发版后旧页面仍可能引用旧 chunk → chunk 加载失败要捕获并提示刷新（`window.addEventListener('error')` / 路由级 `lazy` 失败重试一次）。

---

## 三、状态与数据获取

### 3.1 服务端状态（最容易做错）

- 用 TanStack Query / SWR / Apollo 管理缓存、失效、重试、并发去重。
- `staleTime` 决定"多久算新鲜"，`gcTime` 决定"多久后回收"；默认值通常需要按业务调。
- 轮询用 `refetchInterval`；实时用 SSE/WebSocket 推送后 `setQueryData` 局部更新。
- 乐观更新：先改缓存再请求，失败回滚（`onMutate`/`onError`）。

### 3.2 表单

- 非受控 + 表单库（React Hook Form）性能更好；大表单避免每次输入触发整页渲染。
- 校验：前端即时校验 + 服务端最终校验（前端校验只是体验）。
- 提交：防重复提交（disabled + 请求去重）、失败保留用户输入、成功后的幂等提示。
- 错误映射：按字段展示服务端错误码，不要统一 toast"操作失败"。

---

## 四、列表与长列表

| 规模 | 方案 |
| --- | --- |
| < 200 行 | 直接渲染 + 分页 |
| 200 ~ 5000 | 虚拟列表（TanStack Virtual / react-window） |
| > 5000 | 虚拟列表 + 后端 cursor 分页 + 服务端搜索 |
| 表格（列多） | 列虚拟化 + 固定列 + 懒加载单元格 |

**坑**：虚拟列表 + 动态行高（需 measure）、单元格内异步内容（高度跳变）、滚动恢复（返回列表要回到原位）、全选跨页（要维护选中集合而不是当前页）。

---

## 五、动画与交互

- 优先 CSS transition/animation（合成层友好），JS 动画用 Web Animations API 或 Framer Motion。
- 只动 `transform`/`opacity`，避免动 `width/height/top/left`（触发重排）。
- 列表动画用 `FLIP`；大数据动画考虑 `will-change`（慎用，会占显存）。
- 尊重 `prefers-reduced-motion`。
- 交互反馈 < 100ms 才算"即时"；超过 300ms 必须有 loading。

---

## 六、实时通信（前端侧）

| 方案 | 实现要点 |
| --- | --- |
| 轮询 | 简单；注意页面隐藏时暂停（`visibilitychange`） |
| SSE | 原生 `EventSource`，单向；注意断线重连（浏览器自动重连，但需处理 last-event-id）、代理缓冲（`X-Accel-Buffering: no`） |
| WebSocket | 心跳保活（30s）、断线指数退避重连、消息序号去重、页面隐藏降频 |
| WebRTC | 需要 STUN/TURN，信令服务独立；移动网络切换要重连 |

**流式 UI（AI 场景）**：SSE + 增量渲染；注意 markdown 增量解析性能、自动滚动策略（用户上滑时停止跟随）、中断与重试。

---

## 七、微前端

- 适用条件：多团队独立发布、技术栈异构、存量系统渐进替换。**不是**为了"看起来先进"。
- 方案：Module Federation（运行时共享）、qiankun/single-spa（沙箱 + 路由）、iframe（隔离最强、体验差）、Web Components。
- 最难点不是加载，而是**样式隔离、路由冲突、依赖版本、公共状态、埋点统一**。
- 代价：调试变难、性能损耗、版本矩阵复杂。团队 < 3 个前端组时不要上。

---

## 八、可访问性（a11y）清单

- 语义化标签（`button` 而不是 `div onclick`）；表单 `label` 关联。
- 键盘可达：Tab 顺序、焦点可见（`:focus-visible`）、Esc 关闭弹窗、焦点陷阱（Modal）。
- 对比度 ≥ 4.5:1（正文）/ 3:1（大字号）；颜色不是唯一信息载体。
- 图片 `alt`；图标按钮 `aria-label`；动态区域 `aria-live`。
- 表格用 `th/scope`；复杂组件参考 WAI-ARIA Authoring Practices。
- 验证：键盘走查 + axe DevTools + 屏幕阅读器抽测（VoiceOver/NVDA）。

---

## 九、前端监控与指标

| 维度 | 指标 | 工具 |
| --- | --- | --- |
| 性能 | LCP / INP / CLS / TTFB / FCP | web-vitals + RUM 上报 |
| 错误 | JS 错误、Promise 未捕获、资源加载失败、接口失败率 | Sentry / 自建 |
| 体验 | 白屏率、卡顿（long task）、崩溃（WebView） | 自建埋点 |
| 业务 | 曝光、点击、转化漏斗 | 埋点平台 |
| 版本 | 发布版本、灰度分组 | 构建注入 + 上报维度 |

**错误上报要点**：带 `release`、路由、用户 ID（脱敏）、`sourcemap` 上传、采样率（高频错误限流）、去重（指纹）。

---

## 十、常见疑难速查

| 现象 | 排查 |
| --- | --- |
| 首屏白屏 | 检查 JS 报错、chunk 404、CDN 缓存了旧 HTML、SSR 异常 |
| 内存持续增长 | 监听未解绑、定时器未清、大对象缓存、闭包引用 |
| 滚动卡顿 | 长列表未虚拟化、滚动监听里做重活、`position: fixed` 重绘 |
| 输入卡顿 | 受控组件全量重渲染、同步计算在输入回调里 |
| 布局抖动 | 图片未设尺寸、字体加载、动态插入内容 |
| 移动端 100vh 问题 | 用 `100dvh` 或 JS 计算；软键盘适配 |
| iOS 点击无反应 | 事件委托到 `body`、`cursor: pointer` 缺失、300ms 延迟（现代浏览器已基本消失） |
| 微信内白屏 | 缓存、X5 内核兼容、`--` 变量支持、跨域与 HTTPS 要求 |
