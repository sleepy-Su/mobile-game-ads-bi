SELECT
    stat_date AS "安装日期",
    snapshot_date AS "快照日期",

    CASE acquisition_channel
        WHEN 'facebook_ads' THEN 'Facebook Ads'
        WHEN 'google_ads' THEN 'Google Ads'
        WHEN 'tiktok_ads' THEN 'TikTok Ads'
    END AS "获取渠道",

    CASE device_platform
        WHEN 'ios' THEN 'iOS'
        WHEN 'android' THEN 'Android'
        ELSE device_platform
    END AS "设备平台",

    ad_spend_amount AS "广告花费_USD",
    install_user_count AS "安装用户数",
    payer_user_count AS "付费用户数",
    transaction_count AS "交易笔数",
    purchase_revenue_usd AS "购买收入_USD",

    CASE
        WHEN install_user_count > 0
        THEN 1.0 * payer_user_count / install_user_count
        ELSE NULL
    END AS "付费转化率",

    CASE
        WHEN install_user_count > 0
        THEN 1.0 * ad_spend_amount / install_user_count
        ELSE NULL
    END AS "CPI_USD",

    CASE
        WHEN payer_user_count > 0
        THEN 1.0 * ad_spend_amount / payer_user_count
        ELSE NULL
    END AS "CPP_USD",

    CASE
        WHEN ad_spend_amount > 0
        THEN 1.0 * purchase_revenue_usd / ad_spend_amount
        ELSE NULL
    END AS "ROAS",

    1.0 * purchase_revenue_usd - ad_spend_amount AS "回收差额_USD",

    CASE recovery_status
        WHEN 'recovered' THEN '已覆盖投放花费'
        WHEN 'partial_recovery' THEN '部分回收'
        WHEN 'unrecovered' THEN '暂未产生收入'
        ELSE recovery_status
    END AS "回收状态"

FROM ads_channel_recovery_daily
WHERE acquisition_channel IN (
    'facebook_ads',
    'google_ads',
    'tiktok_ads'
)
ORDER BY
    stat_date,
    acquisition_channel,
    device_platform;