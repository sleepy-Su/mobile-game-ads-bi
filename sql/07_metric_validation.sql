-- 7a.基础检查
-- 1. 统计三张核心表各自有多少行
SELECT 'dim_user' AS table_name, COUNT(*) AS row_count FROM dim_user         -- 统计用户维度表行数，即安装用户数
UNION ALL                                                                    -- 将下一张表的统计结果追加到同一结果集
SELECT 'fact_ad_spend', COUNT(*) FROM fact_ad_spend                          -- 统计广告花费事实表行数，即广告记录数
UNION ALL                                                                    -- 继续追加查询结果
SELECT 'fact_purchase', COUNT(*) FROM fact_purchase;                         -- 统计购买事实表行数，即交易笔数

-- 2. 检查 dim_user 中 user_id 是否重复
SELECT user_id, COUNT(*) AS duplicate_count                                  -- 输出重复的用户 ID 和重复次数
FROM dim_user                                                               -- 从用户维度表查询
GROUP BY user_id                                                            -- 按用户 ID 分组
HAVING COUNT(*) > 1;                                                        -- 只保留出现超过一次的用户 ID

-- 3. 检查 fact_ad_spend 中 campaign_id 是否重复
SELECT campaign_id, COUNT(*) AS duplicate_count                              -- 输出重复的活动 ID 和重复次数
FROM fact_ad_spend                                                          -- 从广告花费事实表查询
GROUP BY campaign_id                                                        -- 按活动 ID 分组
HAVING COUNT(*) > 1;                                                        -- 只保留出现超过一次的活动 ID

-- 4. 检查 fact_purchase 中 transaction_id 是否重复
SELECT transaction_id, COUNT(*) AS duplicate_count                           -- 输出重复的交易 ID 和重复次数
FROM fact_purchase                                                          -- 从购买事实表查询
GROUP BY transaction_id                                                     -- 按交易 ID 分组
HAVING COUNT(*) > 1;                                                        -- 只保留出现超过一次的交易 ID

-- 5. 检查是否存在“有购买记录、但找不到对应用户”的孤儿数据
SELECT COUNT(*) AS orphan_purchase_rows                                     -- 统计无法匹配到用户的购买记录数
FROM fact_purchase p                                                        -- p 是购买事实表的别名
LEFT JOIN dim_user u                                                        -- 左连接用户维度表，保留全部购买记录
    ON p.user_id = u.user_id                                                -- 使用用户 ID 关联两张表
WHERE u.user_id IS NULL;                                                    -- 用户表没有匹配记录时，该字段为空

-- 6. 复算核心业务总量
SELECT
    (SELECT COUNT(*) FROM dim_user) AS install_users                         -- 统计安装用户数
    ,(SELECT COUNT(DISTINCT user_id) FROM fact_purchase) AS paying_users     -- 统计至少有一笔购买的去重用户数
    ,(SELECT COUNT(*) FROM fact_purchase) AS transactions                    -- 统计交易总笔数
    ,(SELECT ROUND(SUM(purchase_amount_usd), 2) FROM fact_purchase) AS revenue_usd
                                                                             -- 汇总 DWD 标准金额字段，得到购买收入
    ,(SELECT ROUND(SUM(ad_spend_amount), 2) FROM fact_ad_spend) AS ad_spend_usd
                                                                             -- 汇总广告花费金额
;                                                                            -- 结束总量查询

-- 7. 错误做法：将用户表直接关联广告花费表
SELECT
    ROUND(SUM(s.ad_spend_amount), 2) AS incorrectly_duplicated_spend         -- 汇总错误放大后的广告花费
FROM fact_ad_spend s                                                        -- s 是广告花费事实表的别名
JOIN dim_user u                                                             -- 直接连接用户表
    ON u.install_date = s.spend_date                                        -- 按日期关联
   AND u.acquisition_channel = s.ad_platform                                -- 按标准渠道关联
   AND u.device_platform = s.device_platform;                               -- 按设备平台关联

-- 8. 正确做法：先将两张表分别聚合到“日期 + 渠道 + 设备平台”粒度
WITH spend_by_key AS (                                                      -- 定义广告花费聚合临时结果
    SELECT
        spend_date                                                          -- 选择广告花费日期
        ,ad_platform                                                        -- 选择标准广告渠道
        ,device_platform                                                    -- 选择设备平台
        ,SUM(ad_spend_amount) AS ad_spend_amount                            -- 汇总同一天的广告花费
    FROM fact_ad_spend                                                      -- 从广告花费事实表读取数据
    GROUP BY spend_date, ad_platform, device_platform                       -- 按日期、渠道、平台聚合
),                                                                           -- 广告花费聚合结束
users_by_key AS (                                                           -- 定义安装用户聚合临时结果
    SELECT
        install_date AS date                                                -- 将安装日期统一命名为 date
        ,acquisition_channel                                                -- 选择用户来源渠道
        ,device_platform                                                    -- 选择设备平台
        ,COUNT(DISTINCT user_id) AS install_users                           -- 统计每个粒度的去重安装用户数
    FROM dim_user                                                           -- 从用户维度表读取数据
    GROUP BY install_date, acquisition_channel, device_platform             -- 按日期、渠道、平台聚合
)                                                                            -- 用户聚合结束
SELECT
    ROUND(SUM(s.ad_spend_amount), 2) AS correct_ad_spend                    -- 汇总聚合后的正确广告花费
    ,SUM(COALESCE(u.install_users, 0)) AS paid_channel_installs             -- 汇总有广告花费渠道的安装用户数
FROM spend_by_key s                                                         -- 使用已聚合的广告花费结果
LEFT JOIN users_by_key u                                                    -- 连接已聚合的用户结果
    ON u.date = s.spend_date                                                -- 按日期匹配
   AND u.acquisition_channel = s.ad_platform                                -- 按渠道匹配
   AND u.device_platform = s.device_platform;                               -- 按平台匹配








-- 7B. 按广告渠道和设备平台计算核心经营指标
WITH metrics_period AS (                                                    -- 定义本次统计的观察期
    SELECT
        MIN(spend_date) AS period_start                                     -- 取广告花费的最早日期作为开始日期
        ,MAX(spend_date) AS period_end                                      -- 取广告花费的最晚日期作为结束日期
        ,(SELECT MAX(snapshot_date) FROM fact_purchase) AS snapshot_date    -- 取购买快照日期
    FROM fact_ad_spend                                                      -- 从广告花费事实表读取日期范围
),                                                                          -- 观察期定义结束
spend_by_channel_device AS (                                                -- 定义广告花费聚合结果
    SELECT
        ad_platform AS acquisition_channel                                  -- 将广告平台作为标准获客渠道
        ,device_platform                                                    -- 保留设备平台
        ,ROUND(SUM(ad_spend_amount), 6) AS ad_spend_usd                     -- 汇总观察期内广告花费
    FROM fact_ad_spend                                                      -- 从广告花费事实表读取数据
    GROUP BY ad_platform, device_platform                                   -- 按渠道和设备平台聚合
),                                                                          -- 广告花费聚合结束
install_by_channel_device AS (                                              -- 定义安装用户聚合结果
    SELECT
        acquisition_channel                                                 -- 选择用户获客渠道
        ,device_platform                                                    -- 选择设备平台
        ,COUNT(DISTINCT user_id) AS install_users                           -- 统计去重安装用户数
    FROM dim_user                                                           -- 从用户维度表读取数据
    WHERE acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
                                                                             -- 只保留广告渠道，排除自然量和未知来源
    GROUP BY acquisition_channel, device_platform                           -- 按渠道和设备平台聚合
),                                                                          -- 安装用户聚合结束
purchase_by_channel_device AS (                                             -- 定义购买用户和收入聚合结果
    SELECT
        u.acquisition_channel                                               -- 从用户表获取获客渠道
        ,u.device_platform                                                  -- 从用户表获取设备平台
        ,COUNT(DISTINCT p.user_id) AS payer_users                           -- 统计去重付费用户数
        ,COUNT(DISTINCT p.transaction_id) AS transaction_count              -- 统计交易笔数
        ,ROUND(SUM(p.purchase_amount_usd), 6) AS revenue_usd                -- 汇总快照期购买收入
    FROM fact_purchase p                                                    -- 从购买事实表读取交易
    JOIN dim_user u                                                         -- 关联用户维度表以获取来源渠道
        ON p.user_id = u.user_id                                            -- 使用用户 ID 关联
    WHERE u.acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
                                                                             -- 只分析广告渠道
    GROUP BY u.acquisition_channel, u.device_platform                       -- 按渠道和设备平台聚合
),                                                                          -- 购买聚合结束
metric_base AS (                                                            -- 将原子指标汇总到同一粒度
    SELECT
        p.period_start                                                      -- 输出观察期开始日期
        ,p.period_end                                                       -- 输出观察期结束日期
        ,p.snapshot_date                                                    -- 输出购买快照日期
        ,i.acquisition_channel                                              -- 输出广告渠道
        ,i.device_platform                                                  -- 输出设备平台
        ,COALESCE(s.ad_spend_usd, 0) AS ad_spend_usd                        -- 无花费记录时补零
        ,i.install_users                                                    -- 输出安装用户数
        ,COALESCE(pc.payer_users, 0) AS payer_users                         -- 无购买时付费用户补零
        ,COALESCE(pc.transaction_count, 0) AS transaction_count             -- 无购买时交易笔数补零
        ,COALESCE(pc.revenue_usd, 0) AS revenue_usd                         -- 无购买时收入补零
    FROM install_by_channel_device i                                        -- 以广告渠道安装用户为主表
    CROSS JOIN metrics_period p                                             -- 为每个渠道组合附加同一观察期
    LEFT JOIN spend_by_channel_device s                                     -- 连接聚合后的广告花费
        ON i.acquisition_channel = s.acquisition_channel                    -- 按渠道匹配
       AND i.device_platform = s.device_platform                            -- 按平台匹配
    LEFT JOIN purchase_by_channel_device pc                                 -- 连接聚合后的购买数据
        ON i.acquisition_channel = pc.acquisition_channel                   -- 按渠道匹配
       AND i.device_platform = pc.device_platform                           -- 按平台匹配
)                                                                           -- 同粒度指标基表结束
SELECT
    period_start                                                            -- 输出观察期开始日期
    ,period_end                                                             -- 输出观察期结束日期
    ,snapshot_date                                                          -- 输出购买快照日期
    ,acquisition_channel                                                    -- 输出渠道
    ,device_platform                                                        -- 输出平台
    ,ad_spend_usd                                                           -- 输出广告花费原子指标
    ,install_users                                                          -- 输出安装用户原子指标
    ,payer_users                                                            -- 输出付费用户原子指标
    ,transaction_count                                                      -- 输出交易笔数原子指标
    ,revenue_usd                                                            -- 输出购买收入原子指标
    ,ROUND(1.0 * payer_users / install_users, 6) AS payer_conversion_rate   -- 计算付费转化率
    ,ROUND(revenue_usd / install_users, 6) AS arpu_paid_channel             -- 计算广告渠道用户平均收入
    ,CASE
        WHEN payer_users = 0 THEN NULL                                      -- 无付费用户时分母无效，返回空值
        ELSE ROUND(revenue_usd / payer_users, 6)                            -- 计算付费用户平均收入
     END AS arppu_paid_channel                                              -- ARPPU 指标别名
    ,CASE
        WHEN install_users = 0 THEN NULL                                    -- 无安装用户时无法计算安装成本
        ELSE ROUND(ad_spend_usd / install_users, 6)                         -- 计算单安装成本
     END AS cpi_paid                                                        -- CPI 指标别名
    ,CASE
        WHEN payer_users = 0 THEN NULL                                      -- 无付费用户时无法计算单付费用户成本
        ELSE ROUND(ad_spend_usd / payer_users, 6)                           -- 计算单付费用户获取成本
     END AS cpp_paid                                                        -- CPP 指标别名
    ,CASE
        WHEN ad_spend_usd = 0 THEN NULL                                     -- 无广告花费时无法计算回报率
        ELSE ROUND(revenue_usd / ad_spend_usd, 6)                           -- 计算广告花费回报率
     END AS roas_snapshot                                                   -- ROAS 指标别名
    ,ROUND(revenue_usd - ad_spend_usd, 6) AS recovery_gap_usd               -- 计算收入与花费的回收差额
    ,CASE
        WHEN ad_spend_usd > 0 AND revenue_usd >= ad_spend_usd
            THEN 'recovered'                                                -- 收入覆盖花费时标记已回收
        WHEN ad_spend_usd > 0 AND revenue_usd > 0
            THEN 'partial_recovery'                                         -- 有收入但未覆盖花费时标记部分回收
        WHEN ad_spend_usd > 0
            THEN 'unrecovered'                                              -- 有花费但无收入时标记未回收
        ELSE 'spend_data_missing'                                           -- 有用户但无花费记录时标记花费缺失
     END AS recovery_status                                                 -- 输出投放回收状态
FROM metric_base                                                            -- 从同粒度指标基表计算结果
ORDER BY acquisition_channel, device_platform;                              -- 按渠道和平台排序





-- 7c
-- 1. 查看 ADS 中六个广告渠道组合的最终指标
SELECT
    acquisition_channel,                          -- 广告渠道
    device_platform,                              -- 设备平台
    ad_spend_amount,                              -- 广告花费
    install_user_count,                           -- 安装用户数
    payer_user_count,                             -- 付费用户数
    transaction_count,                            -- 交易笔数
    ROUND(purchase_revenue_usd, 2) AS revenue_usd,-- 购买收入
    payer_conversion_rate,                        -- 付费转化率
    arpu_snapshot,                                -- 广告渠道 ARPU
    arppu_snapshot,                               -- 付费用户 ARPPU
    cpi_paid,                                     -- 单安装成本
    cpp_paid,                                     -- 单付费用户成本
    roas_snapshot,                                -- 广告花费回报率
    recovery_gap_usd,                             -- 收入减花费的回收差额
    recovery_status                               -- 投放回收状态
FROM ads_channel_recovery_period                  -- 查询 ADS 渠道汇总表
WHERE acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
                                                   -- 只保留三个广告渠道
ORDER BY acquisition_channel, device_platform;     -- 按渠道和平台排序



-- 2. DWD、DWS、ADS 三层核心总量对账
SELECT
    'DWD' AS layer,                               -- 标记数据来自 DWD 明细层
    (SELECT COUNT(*) FROM dim_user) AS install_users,
                                                   -- 统计安装用户
    (SELECT COUNT(DISTINCT user_id) FROM fact_purchase) AS payer_users,
                                                   -- 统计付费用户
    (SELECT COUNT(*) FROM fact_purchase) AS transactions,
                                                   -- 统计交易笔数
    (SELECT ROUND(SUM(purchase_amount_usd), 2) FROM fact_purchase) AS revenue_usd,
                                                   -- 汇总购买收入
    (SELECT ROUND(SUM(ad_spend_amount), 2) FROM fact_ad_spend) AS ad_spend_usd
                                                   -- 汇总广告花费
UNION ALL                                         -- 追加 DWS 汇总结果
SELECT
    'DWS',
    SUM(install_user_count),                      -- 汇总 DWS 安装用户
    SUM(payer_user_count),                        -- 汇总 DWS 付费用户
    SUM(transaction_count),                       -- 汇总 DWS 交易笔数
    ROUND(SUM(purchase_revenue_usd), 2),          -- 汇总 DWS 收入
    ROUND(SUM(ad_spend_amount), 2)                -- 汇总 DWS 花费
FROM dws_channel_device_daily                     -- 查询 DWS 日粒度汇总表
UNION ALL                                         -- 追加 ADS 汇总结果
SELECT
    'ADS',
    SUM(install_user_count),                      -- 汇总 ADS 安装用户
    SUM(payer_user_count),                        -- 汇总 ADS 付费用户
    SUM(transaction_count),                       -- 汇总 ADS 交易笔数
    ROUND(SUM(purchase_revenue_usd), 2),          -- 汇总 ADS 收入
    ROUND(SUM(ad_spend_amount), 2)                -- 汇总 ADS 花费
FROM ads_channel_recovery_period;                 -- 查询 ADS 渠道汇总表


-- 3. 单独汇总三个广告渠道的付费大盘
SELECT
    ROUND(SUM(ad_spend_amount), 2) AS ad_spend_usd,          -- 广告花费
    SUM(install_user_count) AS install_users,                -- 广告渠道安装用户
    SUM(payer_user_count) AS payer_users,                    -- 广告渠道付费用户
    SUM(transaction_count) AS transactions,                  -- 广告渠道交易笔数
    ROUND(SUM(purchase_revenue_usd), 2) AS revenue_usd,      -- 广告渠道收入
    ROUND(1.0 * SUM(payer_user_count) / SUM(install_user_count), 6)
        AS payer_conversion_rate,                            -- 广告渠道整体转化率
    ROUND(SUM(purchase_revenue_usd) / SUM(install_user_count), 6)
        AS arpu_paid_channel,                                -- 广告渠道整体 ARPU
    ROUND(SUM(purchase_revenue_usd) / SUM(payer_user_count), 6)
        AS arppu_paid_channel,                               -- 广告渠道整体 ARPPU
    ROUND(SUM(ad_spend_amount) / SUM(install_user_count), 6)
        AS cpi_paid,                                         -- 广告渠道整体 CPI
    ROUND(SUM(ad_spend_amount) / SUM(payer_user_count), 6)
        AS cpp_paid,                                         -- 广告渠道整体 CPP
    ROUND(SUM(purchase_revenue_usd) / SUM(ad_spend_amount), 6)
        AS roas_snapshot,                                    -- 广告渠道整体 ROAS
    ROUND(SUM(purchase_revenue_usd) - SUM(ad_spend_amount), 2)
        AS recovery_gap_usd                                  -- 整体回收差额
FROM ads_channel_recovery_period                             -- 查询 ADS 汇总表
WHERE acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads');
                                                              -- 只汇总广告渠道


-- 4. 检查数据质量监控结果
SELECT
    check_name,                                   -- 检查项名称
    observed_value,                               -- 实际观测值
    expected_value,                               -- 期望值
    status                                        -- 检查状态
FROM ads_data_quality_monitor                     -- 查询质量监控表
ORDER BY check_name;                              -- 按检查项排序

-- 5. 补充检查：有多少广告渠道安装用户没有对应花费记录
SELECT
    COUNT(*) AS paid_users_without_spend_match    -- 统计无法匹配花费的用户数
FROM dim_user u                                   -- 查询用户维度表
WHERE u.acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
                                                   -- 只检查广告渠道
  AND NOT EXISTS (                                -- 确认不存在对应花费记录
      SELECT 1                                    -- 找到任意一条匹配记录即可
      FROM (
          SELECT DISTINCT
              spend_date,                          -- 取花费日期组合
              ad_platform,                         -- 取广告渠道
              device_platform                      -- 取设备平台
          FROM fact_ad_spend                       -- 从广告花费表读取
      ) s                                         -- 将花费表定义为 s
      WHERE s.spend_date = u.install_date          -- 日期必须相同
        AND s.ad_platform = u.acquisition_channel  -- 渠道必须相同
        AND s.device_platform = u.device_platform  -- 平台必须相同
  );