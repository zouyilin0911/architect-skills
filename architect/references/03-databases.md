# 03 · 数据库

---

## 一、关系型数据库

### 1.1 MySQL 必须掌握的点

- **InnoDB**：聚簇索引（主键即数据）、B+ 树、MVCC（undo log + ReadView）、redo log（WAL，崩溃恢复）、double write、change buffer。
- **隔离级别**：RR 下快照读 + 当前读的差异；幻读由间隙锁（next-key lock）解决；RC 在生产中常用（减少间隙锁，binlog 需 ROW 格式）。
- **索引**：最左前缀、覆盖索引、索引下推（ICP）、回表代价、区分度、联合索引顺序（等值在前、范围在后）。
- **锁**：行锁基于索引（**没走索引会退化为锁全表**）、MDL、死锁检测（`innodb_deadlock_detect`）与死锁日志分析。
- **复制**：异步/半同步/组复制（MGR）；主从延迟原因（大事务、无主键表、从库单线程回放）；延迟读问题用"强制走主库"或 GTID 等待。

**慢 SQL 定位流程**：`slow_query_log` → `EXPLAIN` / `EXPLAIN ANALYZE` → 看 type/rows/filtered/Using filesort/temporary → 加索引或改写（避免 `%like`、函数包裹列、隐式转换、大 offset 分页）。

### 1.2 PostgreSQL 的优势场景

- 更强的 SQL 能力：窗口函数、CTE、JSONB、GIN/GiST 索引、全文检索、扩展（PostGIS、TimescaleDB、pgvector）。
- MVCC 实现不同（无 undo，靠 vacuum），**长事务会导致表膨胀**。
- 适合：复杂查询、地理信息、向量检索、需要严格事务与扩展性的系统。

### 1.3 分库分表

**先问：能不能不分？** 顺序：索引优化 → 归档冷数据 → 读写分离 → 分区表 → 分库分表。

- 中间件：ShardingSphere（Java）、Vitess（MySQL）、ProxySQL；或应用层自研路由。
- 分片键选择：高基数、分布均匀、**查询必带**（否则广播查询）。用户维度优先 `user_id`，订单可 `user_id` 分片 + `order_id` 基因法（订单号内嵌用户位）。
- 难题与解法：

| 难题 | 解法 |
| --- | --- |
| 跨分片分页/排序 | 二次查询（各分片取 N 再归并）、宽表/ES 冗余 |
| 跨分片聚合 | 汇总表、异步预计算、ES/ClickHouse 做分析 |
| 跨分片事务 | 避免（按分片键路由）、Seata、最终一致 |
| 全局唯一 ID | 雪花（含机器位）、号段模式、Redis INCR |
| 扩容 | 一致性哈希 / 预分片（1024 逻辑分片映射到物理库）/ 双写迁移 |

---

## 二、NoSQL 与 NewSQL

| 类型 | 代表 | 数据模型 | 强项 | 弱项 / 不适合 |
| --- | --- | --- | --- | --- |
| KV / 缓存 | Redis | KV + 多结构 | 极低延迟、丰富结构 | 持久化与容量成本，不能当唯一真相 |
| 文档 | MongoDB | BSON 文档 | 灵活 schema、聚合管道 | 跨文档事务弱、内存占用 |
| 宽表 | HBase / Cassandra | 稀疏列族 | 海量写入、随机读（按 RowKey） | 无二级索引（弱）、查询受限 |
| 搜索 | Elasticsearch / OpenSearch | 倒排索引 | 全文检索、聚合分析 | 非事务、写入放大、**不能当主库** |
| 列式 OLAP | ClickHouse / Doris / StarRocks | 列存 | 亿级聚合秒级 | 点更新弱、并发受限 |
| 时序 | InfluxDB / TDengine / Prometheus | 时间线 | 高压缩、降采样 | 通用查询弱 |
| 图 | Neo4j / NebulaGraph | 点边 | 多跳关系（社交、风控、知识图谱） | 生态与运维成本 |
| 向量 | Milvus / Qdrant / pgvector | 向量 + 元数据 | ANN 检索（RAG） | 需要与元数据/权限结合 |
| NewSQL | TiDB / OceanBase / CockroachDB | 分布式 SQL | 水平扩展 + 强一致 + 兼容 MySQL | 成本高、延迟略高于单机、运维要求高 |

### 2.1 Redis 深入

- 数据结构选型：String（计数/对象序列化）、Hash（对象字段）、ZSet（排行榜/延时队列）、List（队列）、Set（去重/交集）、Bitmap（签到/布隆）、HyperLogLog（UV 估算）、Stream（轻量消息）。
- 持久化：RDB（快照，恢复快但可能丢）、AOF（appendfsync everysec，最多丢 1s）、混合持久化。
- 集群：Cluster 分片（16384 slot）、主从 + Sentinel、跨机房同步（RedisShake / 主动复制）。
- 大 key：单 key 元素过多/过大 → 阻塞主线程、迁移卡顿。拆分 + 监控（`--bigkeys`、`MEMORY USAGE`）。
- 注意：Redis 事务（MULTI）非严格 ACID，Lua 才是原子性保障；`KEYS *` 禁用（用 SCAN）。

### 2.2 Elasticsearch 要点

- 倒排索引 + 段合并（segment merge）；refresh（1s 默认）决定可见性延迟。
- mapping 要显式定义（`text` vs `keyword`、`doc_values`、禁用 `_source` 的场景）。
- 分片设计：单分片 10~50GB，分片数 ≈ 数据量/30GB，避免过度分片。
- 一致性：`refresh=wait_for`（写后可搜）、`wait_for_active_shards`；不是事务型存储。
- 典型架构：MySQL 为准 + binlog → ES 做检索（Canal/Debezium + 自建同步或 Logstash）。

---

## 三、选型决策

### 3.1 从访问模式出发

| 访问模式 | 首选 |
| --- | --- |
| 强事务 + 复杂查询，量级 < 单机上限 | MySQL / PostgreSQL |
| 强事务 + 需要水平扩展 | TiDB / OceanBase |
| 海量 KV 随机读写、低延迟 | HBase / Cassandra / Redis(热数据) |
| 全文检索 / 日志分析 | Elasticsearch |
| 大规模聚合分析（BI） | ClickHouse / Doris / StarRocks |
| 文档型、schema 多变 | MongoDB |
| 关系多跳（风控、推荐） | 图数据库 |
| 语义检索 | 向量库 + 倒排/元数据混合 |

### 3.2 决策矩阵模板

| 维度（权重） | MySQL | TiDB | PG | 备注 |
| --- | --- | --- | --- | --- |
| 功能匹配 (25%) | 4 | 4 | 5 | |
| 性能 (20%) | 4 | 3 | 4 | 按实测 |
| 团队熟悉 (20%) | 5 | 2 | 3 | |
| 运维成本 (15%) | 4 | 2 | 3 | |
| 扩展性 (10%) | 2 | 5 | 3 | |
| 成本 (10%) | 4 | 2 | 4 | |
| **加权** | **3.95** | **3.05** | **3.85** | |

> 结论必须配一句：**"当期选 MySQL + 归档；当单表 > 5 亿且写入持续增长时，切 TiDB。"**

---

## 四、数据架构规范（团队级）

- **每张表必须有**：主键、创建/更新时间、业务唯一键、合理的字符集与排序规则。
- **禁止**：无主键表、`SELECT *` 到生产、大事务（> 1000 行）、大字段（blob/text）与热表混放。
- **数据归属**：一张表只属于一个服务，跨服务只能通过 API / 事件 / 数仓获取。
- **变更管理**：DDL 走 gh-ost / pt-online-schema-change；变更评审 + 回滚脚本。
- **冷热分离**：热数据（近 3 个月）在线库；温数据分区表；冷数据归档到对象存储 + 查询引擎（如 ClickHouse/Trino）。
- **备份**：全量 + binlog 增量，定期**恢复演练**（RPO 验证）。
- **安全**：字段级加密（手机号/身份证）、脱敏视图、审计日志、最小权限账号。

---

## 五、故障排查速查

| 现象 | 常见原因 | 动作 |
| --- | --- | --- |
| 连接数打满 | 连接池配置过大/泄漏、慢 SQL 占用 | 看 `processlist`、kill 长事务、调池 |
| 主从延迟暴涨 | 大事务、DDL、从库压力 | 拆分大事务、并行复制、读主 |
| 死锁频繁 | 加锁顺序不一致、缺索引 | 分析 `SHOW ENGINE INNODB STATUS`，统一顺序 |
| CPU 100% | 慢查询、全表扫描、缺索引 | 慢日志 + EXPLAIN |
| 磁盘暴涨 | binlog 未清理、undo 膨胀、大表 | 清理策略、purge、归档 |
| ES 查询变慢 | 分片过多、深分页、聚合爆内存 | 调分片、search_after、限制聚合 |
