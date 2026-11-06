# 数仓分层设计：逻辑模型版

## 1. 职责边界

| 角色 | 主要职责 |
|---|---|
| 数据产品经理 | 定义业务目标、指标口径、数据粒度、关联规则、质量门槛和验收标准 |
| 数据开发 | 物理建表、分区、索引、ETL、调度、权限和性能优化 |
| 本演示库 | 用 SQLite 模拟四层数据链路，用于验证口径，不替代生产数仓实现 |

## 2. 数据链路

```text
原始 CSV / TSV
  -> ODS：保留原始记录
  -> DWD：清洗字段、统一渠道、建立主键
  -> DWS：按日期、渠道、设备平台汇总
  -> ADS：生成看板指标和投放回收状态
```

SQLite 不支持 PostgreSQL 风格的独立 Schema，因此演示库使用表名前缀区分层级：
`ods_`、`dim_` / `fact_`、`dws_`、`ads_`。

## 3. ODS 层

| 表 | 粒度 | 说明 |
|---|---|---|
| ods_ad_spend | 一条原始广告记录 | 保留原始日期、金额和名称 |
| ods_user_source | 一名用户的一条安装来源记录 | 保留原始来源枚举 |
| ods_purchases | 一笔原始购买记录 | 保留原始日期、金额和 LTV |

ODS 追加 `source_file`、`ingest_batch_id`、`ingested_at` 作为审计字段。

## 4. DWD 层

| 表 | 粒度 | 主键 | 关键规则 |
|---|---|---|---|
| dim_channel | 一个标准渠道 | acquisition_channel | 区分 organic、三个付费渠道和 unknown |
| dim_user | 一名用户 | user_id | 渠道标准化；保留原始渠道 |
| fact_ad_spend | 一条广告花费记录 | campaign_id | 花费日期、广告平台、设备平台 |
| fact_purchase | 一笔交易 | transaction_id | user_id 允许重复；日期改名为 snapshot_date |

## 5. DWS 层

| 表 | 粒度 |
|---|---|
| dws_install_daily_channel_device | 日期 × 渠道 × 设备平台 |
| dws_spend_daily_channel_device | 日期 × 渠道 × 设备平台 |
| dws_user_purchase_snapshot | 用户 × 快照日期 |
| dws_channel_device_daily | 日期 × 渠道 × 设备平台 × 快照日期 |

广告花费和用户指标必须先分别聚合到相同粒度，再进行关联，避免花费按用户行重复放大。

## 6. ADS 层

| 表 | 用途 |
|---|---|
| ads_business_overview | 项目总体指标 |
| ads_channel_recovery_daily | 每日渠道回收表 |
| ads_channel_recovery_period | 周期渠道对比表 |
| ads_data_quality_monitor | 数据质量和指标勾稽结果 |

核心指标包括：

- 安装用户数；
- 快照购买用户数；
- 快照购买转化率；
- 快照 ARPU；
- 快照 ARPPU；
- CPI（Cost per Install，安装成本）；
- CPP（Cost per Payer，付费用户获取成本，本项目自定义口径）；
- ROAS（Return on Ad Spend，广告花费回报）；
- 投放回收差额和投放回收状态。

## 7. 刷新与回刷

当前数据集是静态快照，每次运行全量重建数据库，保证结果可重复。

模拟生产环境时：

1. ODS 按文件批次加载。
2. DWD 按主键 MERGE/UPSERT。
3. DWS 重算受影响的日期和用户分区。
4. ADS 重算受影响日期与周期汇总。
5. 渠道映射、购买快照或指标公式变化时，从对应起点向下游回刷。

## 8. 数据边界

- 购买记录只有 `2024-08-31` 快照，不计算每日购买趋势。
- 不计算 D1、D7、D30 留存。
- 不计算真实首购时间和复购周期。
- 不计算 CTR、CPC、CPM。
- 用户表没有 campaign_id，不计算活动级转化或活动级 ROAS。
- `ltv_raw` 不参与核心指标。
