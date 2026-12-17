# 04 · 大数据

---

## 一、技术栈全景

```
采集：Flume / Filebeat / DataX / Flink CDC / Canal / Debezium / Kafka Connect
传输：Kafka / Pulsar
存储：HDFS / OSS-S3 / HBase / Iceberg / Hudi / Paimon
计算：Spark（批） / Flink（流） / Trino·Presto（交互） / Hive（离线 SQL）
查询服务：ClickHouse / Doris / StarRocks / ES
调度：Airflow / DolphinScheduler / Azkaban
元数据与治理：Hive Metastore / Atlas / DataHub / 血缘与质量
```

**数仓分层**：ODS（原始）→ DWD（明细）→ DWS（汇总）→ ADS（应用/指标）。分层价值：复用、口径统一、可回溯。

**离线 vs 实时**：离线 T+1 天级，成本低、口径稳；实时分钟/秒级，成本高、运维复杂。多数业务应"实时看板 + 离线修正"（Lambda 简化版），而不是全量实时。

---

## 二、Hive

- 本质：SQL → MapReduce/Tez/Spark 任务 + Hive Metastore 元数据。
- 表类型：内部表 vs 外部表（**生产用外部表**，删表不删数据）、分区表（按 dt/hour，必用）、分桶表（抽样/join 优化）。
- 文件格式：Text → Parquet/ORC（列存 + 压缩），分区 + 列存 + 谓词下推是性能三件套。
- 优化：分区裁剪、小文件合并（`hive.merge`）、数据倾斜（加盐、`map join`、调整 reduce 数）、`ORC` + `ZSTD`。
- 定位：**离线批处理的历史包袱**，新项目多迁到 Spark on 湖仓 / Trino。

---

## 三、Flink（重点）

### 3.1 运行时模型

- JobManager（调度、Checkpoint 协调）+ TaskManager（Slot 执行）。
- 算子链（operator chain）合并以减少序列化；并行度 = 算子级配置。
- 内存模型：TaskManager 内存分 Network / Managed（RocksDB）/ Framework / Heap。

### 3.2 时间与窗口

| 概念 | 说明 |
| --- | --- |
| Event Time | 事件发生时间，生产首选（可重放、结果确定） |
| Processing Time | 处理时间，简单但结果不稳定 |
| Ingestion Time | 进入 Flink 的时间 |
| Watermark | 进度标记，`watermark = maxEventTime - 允许乱序` |
| 窗口 | Tumble（滚动）、Slide（滑动）、Session（会话）、Global + 自定义触发器 |
| 迟到数据 | `allowedLateness` + 侧输出（side output） |

### 3.3 状态与 Exactly-Once

- 状态后端：HashMapStateBackend（内存，小状态）/ EmbeddedRocksDBStateBackend（大状态、增量 checkpoint）。
- Checkpoint：基于 Chandy-Lamport 的 barrier 对齐；`EXACTLY_ONCE` 需要 source 可重放 + sink 幂等/事务。
- 两阶段提交 sink（`TwoPhaseCommitSinkFunction`）+ Kafka 事务 / 支持事务的外部存储 → 端到端 EOS。
- **端到端精确一次的现实做法**：source 位点可回放 + sink 幂等写（唯一键 upsert）+ checkpoint 间隔权衡（越长越省，恢复越慢）。

### 3.4 反压与调优

- 反压（backpressure）来源：下游 sink 慢、数据倾斜、GC、状态过大。
- 定位：Flink Web UI 反压面板、`flink run -m` 指标、火焰图（JFR/async-profiler）、`inPoolUsage`。
- 常见处理：提高并行度、拆分热点 key（加盐/两阶段聚合）、异步 IO（`AsyncDataStream`）、增大 checkpoint 超时、RocksDB 调参（block cache、write buffer）、开启本地恢复。
- **数据倾斜**：keyBy 后某 key 占比过高 → 两阶段聚合 / 局部预聚合 / 动态重平衡（rebalance）。

### 3.5 典型场景

实时数仓（CDC 入湖）、实时风控（CEP/规则）、实时指标（分钟级聚合）、实时特征（Feast/Flink 特征工程）、流式 ETL。

---

## 四、HBase

- 架构：HMaster（元数据、负载均衡）+ RegionServer（读写）+ ZooKeeper（协调）+ HDFS（存储）。
- 模型：RowKey + ColumnFamily + Qualifier + Timestamp + Value；按 RowKey 字典序排列。
- **RowKey 设计是生死线**：避免热点（加盐/哈希前缀/反转时间戳）、满足查询前缀、控制长度（< 100B）。
- 特性：强一致单行、海量写入、按 RowKey 毫秒级随机读；**不适合**：复杂查询、全表扫描、二级索引（Phoenix 可缓解但成本高）。
- 场景：用户画像宽表、消息/订单流水、时序明细、HBase on OSS 做低成本归档。
- 注意：Region 分裂与合并、compaction 风暴、写放大。

---

## 五、Elasticsearch（数据视角）

- 倒排索引 + doc_values（列存，用于聚合排序）；segment 不可变，删除是标记。
- 写入链路：refresh（可见性）→ translog（耐久）→ flush → merge。
- 集群：主节点（管理）+ 数据节点 + 协调节点；分片数规划（单分片 10~50GB）。
- 分析场景：日志（ELK/EFK）、搜索、聚合分析；**不擅长**：高频更新、大事务、精确去重（用 `cardinality` 近似）。
- 与 OLAP 分工：ES 做检索 + 轻聚合，ClickHouse/Doris 做重聚合。

---

## 六、湖仓一体（现代数据架构）

| 方案 | 特点 | 适合 |
| --- | --- | --- |
| Apache Iceberg | 表格式规范，引擎无关（Spark/Flink/Trino），隐藏分区、时间旅行 | 通用湖仓主流 |
| Apache Hudi | 强调 upsert 与增量拉取，COW/MOR | CDC 入湖 |
| Apache Paimon | Flink 原生，流批一体，LSM 结构 | 实时湖仓（Flink 生态） |
| Delta Lake | Spark 生态强，ACID 事务 | Databricks 体系 |

湖仓价值：对象存储（便宜）+ 表格式（ACID/元数据/时间旅行）+ 多引擎（一份数据多种计算）。代价：小文件治理、元数据服务、权限与血缘。

---

## 七、数据治理（架构师必须管）

- **口径**：指标定义唯一（指标平台/语义层），避免"同名不同义"。
- **血缘**：字段级血缘（Atlas/DataHub/OpenLineage），影响分析必备。
- **质量**：完整性、唯一性、及时性、有效性、一致性五类规则 + 阻断式校验（脏数据不进 DWD）。
- **成本**：存储生命周期（热/温/冷）、计算资源队列与配额、无用表下线。
- **安全**：分级分类（P0~P3）、脱敏、行/列级权限（Ranger/Sentry）、审计。
- **SLA**：任务产出时间承诺 + 延误告警 + 基线优先级（核心任务抢占资源）。

---

## 八、实时链路参考架构

```
业务库 --CDC(Debezium/Flink CDC)--> Kafka --> Flink(清洗/聚合/打宽)
   ├--> Paimon/Iceberg(明细入湖) --> Trino/Spark(批/交互)
   ├--> ClickHouse/Doris(实时 OLAP 服务)
   └--> Redis/HBase(点查服务)
监控：Lag、Checkpoint 时长、反压、数据质量、任务 SLA
```

**关键取舍**：链路越短越好维护；每增加一跳就多一个故障点与延迟源。能在一个 Flink 作业里完成的宽表，不要拆三段。

---

## 九、容量与常见坑

- 小文件问题：写入端控制文件大小（128MB~1GB）、定时 compaction。
- Kafka 到湖的延迟：checkpoint 间隔决定可见性（分钟级），对实时性要求高的走 OLAP 直写。
- 状态爆炸：TTL、状态清理、窗口合并；RocksDB 状态大时必须开增量 checkpoint。
- Exactly-Once 幻觉：sink 不支持事务时只能做到"至少一次 + 幂等"，要提前说明。
- 时区与时间语义：统一 UTC 存储，展示层转换。
