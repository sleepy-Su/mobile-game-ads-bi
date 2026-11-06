# 原始字段字典

## 一、文件概览

| 文件名 | 行数 | 列数 | 一行代表什么 | 主键候选 | 主要时间字段 |
|---|---:|---:|---|---|---|
| ad_spend.csv | 60 | 7 | 某日、某设备平台的广告花费记录 | campaign_id | date |
| user_source.csv | 15,155 | 7 | 一名用户的安装来源记录 | user_id | install_date、install_time |
| purchases.tsv | 1,427 | 5 | 一笔应用内购买记录 | transaction_id | date |

## 二、字段明细

| 文件 | 原字段 | 类型 | 分类 | 业务含义 | 示例 | 质量问题 |
|---|---|---|---|---|---|---|
| ad_spend | campaign_id | 字符串 | 标识 | 每日活动记录 ID，不等同稳定活动 ID | CAMPIOS001 | 60 行全部唯一，需确认跨日规则 |
| ad_spend | campaign_name | 字符串 | 维度 | 广告活动名称 | Summer Splash Discount | 28 个值，跨日期重复 |
| ad_spend | ad_platform | 字符串 | 维度 | 投放平台 | Facebook Ads | 与用户表命名不一致 |
| ad_spend | date | 日期字符串 | 时间 | 广告花费记录日期 | 2024-08-01 | 共 30 天 |
| ad_spend | ad_spend | 整数 | 度量 | 广告花费金额 | 500 | 单位待确认，疑似美元 |
| ad_spend | geo_location | 字符串 | 维度 | 投放地区 | US | 只有美国一个值 |
| ad_spend | platform | 字符串 | 维度 | 设备操作系统平台 | ios | 建议统一为小写 |
| user_source | user_id | 字符串 | 标识 | 用户唯一标识 | D7CF8198... | 15,155 行全部唯一 |
| user_source | install_date | 日期字符串 | 时间维度 | 用户安装日期 | 2024-08-01 | 共 30 天，格式正常 |
| user_source | install_time | 时间字符串 | 时间 | 用户安装时刻 | 18:28:25 | 只有时刻，需要与日期组合 |
| user_source | type | 字符串 | 维度 | 用户安装来源 | organic、Google Ads | 缺失 16 行；TikTok 命名不一致 |
| user_source | version | 字符串 | 维度 | 游戏客户端版本 | 2.6.25 | 版本是分类值，不应直接求平均 |
| user_source | platform | 字符串 | 维度 | 用户设备平台 | android | 只有两种取值 |
| user_source | country | 字符串 | 维度 | 用户安装国家 | US | 只有美国一个值 |
| purchases | transaction_id | 字符串 | 标识 | 交易唯一标识 | PUR-10001 | 全部唯一 |
| purchases | user_id | 字符串 | 标识 | 购买用户标识 | D7CF8198... | 1,378 名用户产生 1,427 笔交易 |
| purchases | date | 日期字符串 | 时间 | 交易日期或快照日期 | 2024-08-31 | 只有一天，无法做购买趋势 |
| purchases | value_in_USD | 浮点数 | 度量 | 单笔购买金额，单位为美元 | 1.30 | 所有交易均为 1.30 |
| purchases | ltv | 浮点数 | 派生度量待确认 | 数据方提供的 LTV 字段 | 3.25 | 定义不明，不能直接按交易求和 |

## 三、关联关系

- user_source.user_id 与 purchases.user_id 可用于用户和购买关联。
- ad_spend 与 user_source 只能按日期、广告平台、设备平台做粗粒度对照。
- 缺少用户级 campaign_id，不能做用户级广告活动归因。
- purchases.ltv 是用户级还是交易级尚未确认，不能直接汇总。

## 四、待确认问题

1. ad_spend 的金额单位是否为美元。
2. purchases.date 是否为月底导出日期，而非真实购买日期。
3. purchases.ltv 是累计 LTV、预测 LTV，还是演示用随机值。
4. ltv 是否在同一用户的多笔交易中保持不变。
5. 是否存在购买用户不在 user_source 中的情况。
6. 16 个未知安装来源用户是否产生购买。

## 五、关联关系检查结论

1. purchases 中 1,378 名购买用户均可匹配到 user_source，无孤儿用户记录。
2. purchases 共 1,427 笔交易，其中 1,329 名用户购买 1 笔，49 名用户购买 2 笔。
3. purchases.user_id 重复属于正常的一对多购买关系，不应按 user_id 直接删除记录。
4. 40 名多交易用户在同一用户的交易中存在不同 ltv 值，说明 ltv 不是稳定的交易金额。
5. 411 行 ltv 小于单笔购买金额 value_in_USD，ltv 定义不明确。
6. value_in_USD 全部为 1.30，可作为交易金额保留，但不能据此推断真实商品价格分布。
7. purchases.date 全部为 2024-08-31，应视为快照日期，而非真实购买事件日期。
8. 购买用户从安装日至快照日的间隔为 5 至 30 天，只能用于描述观察窗口，不能当作首购周期。
9. 2 名购买用户的安装来源为空，后续统计渠道转化时需要单列“未知来源”。
10. ltv 暂不进入核心指标和业务看板，除非获得数据方的明确定义。