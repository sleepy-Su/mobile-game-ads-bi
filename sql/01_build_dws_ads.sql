INSERT OR REPLACE INTO dim_channel (acquisition_channel, channel_name_cn, is_paid) VALUES
    ('organic', '自然量', 0),
    ('facebook_ads', 'Facebook 广告', 1),
    ('google_ads', 'Google 广告', 1),
    ('tiktok_ads', 'TikTok 广告', 1),
    ('unknown', '未知来源', 0);

INSERT INTO dws_install_daily_channel_device (
    install_date,
    acquisition_channel,
    device_platform,
    install_user_count
)
SELECT
    install_date,
    acquisition_channel,
    device_platform,
    COUNT(DISTINCT user_id) AS install_user_count
FROM dim_user
GROUP BY install_date, acquisition_channel, device_platform;

INSERT INTO dws_spend_daily_channel_device (
    spend_date,
    acquisition_channel,
    device_platform,
    ad_spend_amount
)
SELECT
    spend_date,
    ad_platform AS acquisition_channel,
    device_platform,
    SUM(ad_spend_amount) AS ad_spend_amount
FROM fact_ad_spend
GROUP BY spend_date, ad_platform, device_platform;

INSERT INTO dws_user_purchase_snapshot (
    user_id,
    snapshot_date,
    is_payer,
    transaction_count,
    purchase_amount_usd,
    multi_transaction_user_flag
)
SELECT
    user_id,
    snapshot_date,
    1 AS is_payer,
    COUNT(DISTINCT transaction_id) AS transaction_count,
    SUM(purchase_amount_usd) AS purchase_amount_usd,
    CASE
        WHEN COUNT(DISTINCT transaction_id) > 1 THEN 1
        ELSE 0
    END AS multi_transaction_user_flag
FROM fact_purchase
GROUP BY user_id, snapshot_date;

INSERT INTO dws_channel_device_daily (
    stat_date,
    acquisition_channel,
    device_platform,
    snapshot_date,
    ad_spend_amount,
    install_user_count,
    payer_user_count,
    transaction_count,
    purchase_revenue_usd
)
WITH snapshot AS (
    SELECT MAX(snapshot_date) AS snapshot_date
    FROM fact_purchase
),
purchase_by_cohort AS (
    SELECT
        u.install_date,
        u.acquisition_channel,
        u.device_platform,
        COUNT(DISTINCT p.user_id) AS payer_user_count,
        COUNT(DISTINCT p.transaction_id) AS transaction_count,
        SUM(p.purchase_amount_usd) AS purchase_revenue_usd
    FROM fact_purchase AS p
    JOIN dim_user AS u
        ON p.user_id = u.user_id
    GROUP BY u.install_date, u.acquisition_channel, u.device_platform
),
keys AS (
    SELECT install_date AS stat_date, acquisition_channel, device_platform
    FROM dws_install_daily_channel_device
    UNION
    SELECT spend_date AS stat_date, acquisition_channel, device_platform
    FROM dws_spend_daily_channel_device
)
SELECT
    k.stat_date,
    k.acquisition_channel,
    k.device_platform,
    s.snapshot_date,
    COALESCE(sp.ad_spend_amount, 0) AS ad_spend_amount,
    COALESCE(i.install_user_count, 0) AS install_user_count,
    COALESCE(pc.payer_user_count, 0) AS payer_user_count,
    COALESCE(pc.transaction_count, 0) AS transaction_count,
    COALESCE(pc.purchase_revenue_usd, 0) AS purchase_revenue_usd
FROM keys AS k
CROSS JOIN snapshot AS s
LEFT JOIN dws_install_daily_channel_device AS i
    ON k.stat_date = i.install_date
   AND k.acquisition_channel = i.acquisition_channel
   AND k.device_platform = i.device_platform
LEFT JOIN dws_spend_daily_channel_device AS sp
    ON k.stat_date = sp.spend_date
   AND k.acquisition_channel = sp.acquisition_channel
   AND k.device_platform = sp.device_platform
LEFT JOIN purchase_by_cohort AS pc
    ON k.stat_date = pc.install_date
   AND k.acquisition_channel = pc.acquisition_channel
   AND k.device_platform = pc.device_platform;

INSERT INTO ads_channel_recovery_daily (
    stat_date,
    acquisition_channel,
    device_platform,
    snapshot_date,
    ad_spend_amount,
    install_user_count,
    payer_user_count,
    transaction_count,
    purchase_revenue_usd,
    payer_conversion_rate,
    arpu_snapshot,
    arppu_snapshot,
    cpi_paid,
    cpp_paid,
    roas_snapshot,
    recovery_gap_usd,
    recovery_status
)
SELECT
    stat_date,
    acquisition_channel,
    device_platform,
    snapshot_date,
    ad_spend_amount,
    install_user_count,
    payer_user_count,
    transaction_count,
    purchase_revenue_usd,
    ROUND(
        CASE WHEN install_user_count = 0 THEN NULL
             ELSE 1.0 * payer_user_count / install_user_count END,
        6
    ) AS payer_conversion_rate,
    ROUND(
        CASE WHEN install_user_count = 0 THEN NULL
             ELSE purchase_revenue_usd / install_user_count END,
        6
    ) AS arpu_snapshot,
    ROUND(
        CASE WHEN payer_user_count = 0 THEN NULL
             ELSE purchase_revenue_usd / payer_user_count END,
        6
    ) AS arppu_snapshot,
    ROUND(
        CASE WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
              AND install_user_count > 0
             THEN ad_spend_amount / install_user_count END,
        6
    ) AS cpi_paid,
    ROUND(
        CASE WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
              AND payer_user_count > 0
             THEN ad_spend_amount / payer_user_count END,
        6
    ) AS cpp_paid,
    ROUND(
        CASE WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
              AND ad_spend_amount > 0
             THEN purchase_revenue_usd / ad_spend_amount END,
        6
    ) AS roas_snapshot,
    ROUND(purchase_revenue_usd - ad_spend_amount, 6) AS recovery_gap_usd,
    CASE
        WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
             AND ad_spend_amount > 0
             AND purchase_revenue_usd >= ad_spend_amount
            THEN 'recovered'
        WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
             AND ad_spend_amount > 0
             AND purchase_revenue_usd > 0
            THEN 'partial_recovery'
        WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
             AND ad_spend_amount > 0
             AND purchase_revenue_usd = 0
            THEN 'unrecovered'
        WHEN acquisition_channel = 'organic'
             AND ad_spend_amount = 0
             AND purchase_revenue_usd > 0
            THEN 'organic_revenue'
        WHEN acquisition_channel = 'unknown'
             AND purchase_revenue_usd > 0
            THEN 'unknown_source_revenue'
        WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
             AND ad_spend_amount = 0
             AND purchase_revenue_usd > 0
            THEN 'spend_data_missing'
        ELSE 'no_activity'
    END AS recovery_status
FROM dws_channel_device_daily;

INSERT INTO ads_channel_recovery_period (
    acquisition_channel,
    device_platform,
    snapshot_date,
    ad_spend_amount,
    install_user_count,
    payer_user_count,
    transaction_count,
    purchase_revenue_usd,
    payer_conversion_rate,
    arpu_snapshot,
    arppu_snapshot,
    cpi_paid,
    cpp_paid,
    roas_snapshot,
    recovery_gap_usd,
    recovery_status
)
SELECT
    acquisition_channel,
    device_platform,
    MAX(snapshot_date) AS snapshot_date,
    SUM(ad_spend_amount) AS ad_spend_amount,
    SUM(install_user_count) AS install_user_count,
    SUM(payer_user_count) AS payer_user_count,
    SUM(transaction_count) AS transaction_count,
    SUM(purchase_revenue_usd) AS purchase_revenue_usd,
    ROUND(
        CASE WHEN SUM(install_user_count) = 0 THEN NULL
             ELSE 1.0 * SUM(payer_user_count) / SUM(install_user_count) END,
        6
    ) AS payer_conversion_rate,
    ROUND(
        CASE WHEN SUM(install_user_count) = 0 THEN NULL
             ELSE SUM(purchase_revenue_usd) / SUM(install_user_count) END,
        6
    ) AS arpu_snapshot,
    ROUND(
        CASE WHEN SUM(payer_user_count) = 0 THEN NULL
             ELSE SUM(purchase_revenue_usd) / SUM(payer_user_count) END,
        6
    ) AS arppu_snapshot,
    ROUND(
        CASE WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
              AND SUM(install_user_count) > 0
             THEN SUM(ad_spend_amount) / SUM(install_user_count) END,
        6
    ) AS cpi_paid,
    ROUND(
        CASE WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
              AND SUM(payer_user_count) > 0
             THEN SUM(ad_spend_amount) / SUM(payer_user_count) END,
        6
    ) AS cpp_paid,
    ROUND(
        CASE WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
              AND SUM(ad_spend_amount) > 0
             THEN SUM(purchase_revenue_usd) / SUM(ad_spend_amount) END,
        6
    ) AS roas_snapshot,
    ROUND(SUM(purchase_revenue_usd) - SUM(ad_spend_amount), 6) AS recovery_gap_usd,
    CASE
        WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
             AND SUM(ad_spend_amount) > 0
             AND SUM(purchase_revenue_usd) >= SUM(ad_spend_amount)
            THEN 'recovered'
        WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
             AND SUM(ad_spend_amount) > 0
             AND SUM(purchase_revenue_usd) > 0
            THEN 'partial_recovery'
        WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
             AND SUM(ad_spend_amount) > 0
             AND SUM(purchase_revenue_usd) = 0
            THEN 'unrecovered'
        WHEN acquisition_channel = 'organic'
             AND SUM(ad_spend_amount) = 0
             AND SUM(purchase_revenue_usd) > 0
            THEN 'organic_revenue'
        WHEN acquisition_channel = 'unknown'
             AND SUM(purchase_revenue_usd) > 0
            THEN 'unknown_source_revenue'
        WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
             AND SUM(ad_spend_amount) = 0
             AND SUM(purchase_revenue_usd) > 0
            THEN 'spend_data_missing'
        ELSE 'no_activity'
    END AS recovery_status
FROM dws_channel_device_daily
GROUP BY acquisition_channel, device_platform;

INSERT INTO ads_business_overview (
    period_start,
    period_end,
    snapshot_date,
    install_user_count,
    paid_install_user_count,
    organic_install_user_count,
    unknown_install_user_count,
    payer_user_count,
    transaction_count,
    ad_spend_amount,
    purchase_revenue_usd,
    payer_conversion_rate,
    arpu_snapshot,
    arppu_snapshot,
    cpi_paid,
    cpp_paid,
    roas_snapshot,
    recovery_gap_usd
)
WITH period AS (
    SELECT
        MIN(stat_date) AS period_start,
        MAX(stat_date) AS period_end
    FROM dws_channel_device_daily
),
totals AS (
    SELECT
        MAX(snapshot_date) AS snapshot_date,
        SUM(install_user_count) AS install_user_count,
        SUM(CASE WHEN acquisition_channel IN ('facebook_ads', 'google_ads', 'tiktok_ads')
                 THEN install_user_count ELSE 0 END) AS paid_install_user_count,
        SUM(CASE WHEN acquisition_channel = 'organic'
                 THEN install_user_count ELSE 0 END) AS organic_install_user_count,
        SUM(CASE WHEN acquisition_channel = 'unknown'
                 THEN install_user_count ELSE 0 END) AS unknown_install_user_count,
        SUM(payer_user_count) AS payer_user_count,
        SUM(transaction_count) AS transaction_count,
        SUM(ad_spend_amount) AS ad_spend_amount,
        SUM(purchase_revenue_usd) AS purchase_revenue_usd
    FROM ads_channel_recovery_period
)
SELECT
    period_start,
    period_end,
    snapshot_date,
    install_user_count,
    paid_install_user_count,
    organic_install_user_count,
    unknown_install_user_count,
    payer_user_count,
    transaction_count,
    ad_spend_amount,
    purchase_revenue_usd,
    ROUND(CASE WHEN install_user_count = 0 THEN NULL
               ELSE 1.0 * payer_user_count / install_user_count END, 6),
    ROUND(CASE WHEN install_user_count = 0 THEN NULL
               ELSE purchase_revenue_usd / install_user_count END, 6),
    ROUND(CASE WHEN payer_user_count = 0 THEN NULL
               ELSE purchase_revenue_usd / payer_user_count END, 6),
    ROUND(CASE WHEN paid_install_user_count = 0 THEN NULL
               ELSE ad_spend_amount / paid_install_user_count END, 6),
    ROUND(CASE WHEN payer_user_count = 0 THEN NULL
               ELSE ad_spend_amount / payer_user_count END, 6),
    ROUND(CASE WHEN ad_spend_amount = 0 THEN NULL
               ELSE purchase_revenue_usd / ad_spend_amount END, 6),
    ROUND(purchase_revenue_usd - ad_spend_amount, 6)
FROM period CROSS JOIN totals;

INSERT INTO ads_data_quality_monitor (
    check_name,
    observed_value,
    expected_value,
    status,
    checked_at
)
SELECT 'ods_ad_spend_row_count',
       CAST((SELECT COUNT(*) FROM ods_ad_spend) AS TEXT),
       '60',
       CASE WHEN (SELECT COUNT(*) FROM ods_ad_spend) = 60 THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'ods_user_source_row_count',
       CAST((SELECT COUNT(*) FROM ods_user_source) AS TEXT),
       '15155',
       CASE WHEN (SELECT COUNT(*) FROM ods_user_source) = 15155 THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'ods_purchases_row_count',
       CAST((SELECT COUNT(*) FROM ods_purchases) AS TEXT),
       '1427',
       CASE WHEN (SELECT COUNT(*) FROM ods_purchases) = 1427 THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'dim_user_duplicate_user_id',
       CAST((SELECT COUNT(*) - COUNT(DISTINCT user_id) FROM dim_user) AS TEXT),
       '0',
       CASE WHEN (SELECT COUNT(*) - COUNT(DISTINCT user_id) FROM dim_user) = 0
            THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'fact_ad_spend_duplicate_campaign_id',
       CAST((SELECT COUNT(*) - COUNT(DISTINCT campaign_id) FROM fact_ad_spend) AS TEXT),
       '0',
       CASE WHEN (SELECT COUNT(*) - COUNT(DISTINCT campaign_id) FROM fact_ad_spend) = 0
            THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'fact_purchase_duplicate_transaction_id',
       CAST((SELECT COUNT(*) - COUNT(DISTINCT transaction_id) FROM fact_purchase) AS TEXT),
       '0',
       CASE WHEN (SELECT COUNT(*) - COUNT(DISTINCT transaction_id) FROM fact_purchase) = 0
            THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'purchase_orphan_user_id',
       CAST((
           SELECT COUNT(*)
           FROM fact_purchase AS p
           LEFT JOIN dim_user AS u ON p.user_id = u.user_id
           WHERE u.user_id IS NULL
       ) AS TEXT),
       '0',
       CASE WHEN (
           SELECT COUNT(*)
           FROM fact_purchase AS p
           LEFT JOIN dim_user AS u ON p.user_id = u.user_id
           WHERE u.user_id IS NULL
       ) = 0 THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'invalid_acquisition_channel',
       CAST((
           SELECT COUNT(*)
           FROM dim_user
           WHERE acquisition_channel NOT IN
               ('organic', 'facebook_ads', 'google_ads', 'tiktok_ads', 'unknown')
       ) AS TEXT),
       '0',
       CASE WHEN (
           SELECT COUNT(*)
           FROM dim_user
           WHERE acquisition_channel NOT IN
               ('organic', 'facebook_ads', 'google_ads', 'tiktok_ads', 'unknown')
       ) = 0 THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'payer_count_exceeds_install_count',
       CAST((
           SELECT COUNT(*)
           FROM dws_channel_device_daily
           WHERE payer_user_count > install_user_count
       ) AS TEXT),
       '0',
       CASE WHEN (
           SELECT COUNT(*)
           FROM dws_channel_device_daily
           WHERE payer_user_count > install_user_count
       ) = 0 THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'purchase_revenue_usd',
       CAST(ROUND((SELECT SUM(purchase_amount_usd) FROM fact_purchase), 2) AS TEXT),
       '1855.10',
       CASE WHEN ROUND((SELECT SUM(purchase_amount_usd) FROM fact_purchase), 2) = 1855.10
            THEN 'PASS' ELSE 'FAIL' END,
       datetime('now')
UNION ALL
SELECT 'ad_spend_amount',
       CAST(ROUND((SELECT SUM(ad_spend_amount) FROM fact_ad_spend), 2) AS TEXT),
       '20000.00',
       CASE WHEN ROUND((SELECT SUM(ad_spend_amount) FROM fact_ad_spend), 2) = 20000.00
            THEN 'PASS' ELSE 'FAIL' END,
       datetime('now');
