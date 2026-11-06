PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS ads_data_quality_monitor;
DROP TABLE IF EXISTS ads_channel_recovery_period;
DROP TABLE IF EXISTS ads_channel_recovery_daily;
DROP TABLE IF EXISTS ads_business_overview;
DROP TABLE IF EXISTS dws_channel_device_daily;
DROP TABLE IF EXISTS dws_user_purchase_snapshot;
DROP TABLE IF EXISTS dws_spend_daily_channel_device;
DROP TABLE IF EXISTS dws_install_daily_channel_device;
DROP TABLE IF EXISTS fact_purchase;
DROP TABLE IF EXISTS fact_ad_spend;
DROP TABLE IF EXISTS dim_user;
DROP TABLE IF EXISTS dim_channel;
DROP TABLE IF EXISTS ods_purchases;
DROP TABLE IF EXISTS ods_user_source;
DROP TABLE IF EXISTS ods_ad_spend;

-- ODS: raw values are retained as text. Audit fields support traceability.
CREATE TABLE ods_ad_spend (
    campaign_id TEXT,
    campaign_name TEXT,
    ad_platform TEXT,
    "date" TEXT,
    ad_spend TEXT,
    geo_location TEXT,
    platform TEXT,
    source_file TEXT NOT NULL,
    ingest_batch_id TEXT NOT NULL,
    ingested_at TEXT NOT NULL
);

CREATE TABLE ods_user_source (
    user_id TEXT,
    install_date TEXT,
    install_time TEXT,
    "type" TEXT,
    version TEXT,
    platform TEXT,
    country TEXT,
    source_file TEXT NOT NULL,
    ingest_batch_id TEXT NOT NULL,
    ingested_at TEXT NOT NULL
);

CREATE TABLE ods_purchases (
    transaction_id TEXT,
    user_id TEXT,
    "date" TEXT,
    value_in_USD TEXT,
    ltv TEXT,
    source_file TEXT NOT NULL,
    ingest_batch_id TEXT NOT NULL,
    ingested_at TEXT NOT NULL
);

-- DWD: standardized dimensions and facts.
CREATE TABLE dim_channel (
    acquisition_channel TEXT PRIMARY KEY,
    channel_name_cn TEXT NOT NULL,
    is_paid INTEGER NOT NULL CHECK (is_paid IN (0, 1))
);

CREATE TABLE dim_user (
    user_id TEXT PRIMARY KEY,
    install_date TEXT NOT NULL,
    install_time TEXT NOT NULL,
    install_ts TEXT NOT NULL,
    acquisition_channel TEXT NOT NULL,
    acquisition_channel_raw TEXT,
    source_channel_missing_flag INTEGER NOT NULL
        CHECK (source_channel_missing_flag IN (0, 1)),
    app_version TEXT NOT NULL,
    device_platform TEXT NOT NULL,
    country TEXT NOT NULL,
    FOREIGN KEY (acquisition_channel)
        REFERENCES dim_channel (acquisition_channel)
);

CREATE TABLE fact_ad_spend (
    campaign_id TEXT PRIMARY KEY,
    campaign_name TEXT NOT NULL,
    ad_platform TEXT NOT NULL,
    spend_date TEXT NOT NULL,
    ad_spend_amount REAL NOT NULL CHECK (ad_spend_amount >= 0),
    spend_currency_assumed TEXT NOT NULL,
    geo_location TEXT NOT NULL,
    device_platform TEXT NOT NULL,
    FOREIGN KEY (ad_platform)
        REFERENCES dim_channel (acquisition_channel)
);

CREATE TABLE fact_purchase (
    transaction_id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    snapshot_date TEXT NOT NULL,
    purchase_amount_usd REAL NOT NULL CHECK (purchase_amount_usd >= 0),
    ltv_raw REAL,
    ltv_semantics_status TEXT NOT NULL,
    FOREIGN KEY (user_id) REFERENCES dim_user (user_id)
);

-- DWS: reusable aggregates at explicit grains.
CREATE TABLE dws_install_daily_channel_device (
    install_date TEXT NOT NULL,
    acquisition_channel TEXT NOT NULL,
    device_platform TEXT NOT NULL,
    install_user_count INTEGER NOT NULL,
    PRIMARY KEY (install_date, acquisition_channel, device_platform)
);

CREATE TABLE dws_spend_daily_channel_device (
    spend_date TEXT NOT NULL,
    acquisition_channel TEXT NOT NULL,
    device_platform TEXT NOT NULL,
    ad_spend_amount REAL NOT NULL,
    PRIMARY KEY (spend_date, acquisition_channel, device_platform)
);

CREATE TABLE dws_user_purchase_snapshot (
    user_id TEXT NOT NULL,
    snapshot_date TEXT NOT NULL,
    is_payer INTEGER NOT NULL CHECK (is_payer IN (0, 1)),
    transaction_count INTEGER NOT NULL,
    purchase_amount_usd REAL NOT NULL,
    multi_transaction_user_flag INTEGER NOT NULL
        CHECK (multi_transaction_user_flag IN (0, 1)),
    PRIMARY KEY (user_id, snapshot_date)
);

CREATE TABLE dws_channel_device_daily (
    stat_date TEXT NOT NULL,
    acquisition_channel TEXT NOT NULL,
    device_platform TEXT NOT NULL,
    snapshot_date TEXT NOT NULL,
    ad_spend_amount REAL NOT NULL,
    install_user_count INTEGER NOT NULL,
    payer_user_count INTEGER NOT NULL,
    transaction_count INTEGER NOT NULL,
    purchase_revenue_usd REAL NOT NULL,
    PRIMARY KEY (stat_date, acquisition_channel, device_platform)
);

-- ADS: business-facing outputs.
CREATE TABLE ads_business_overview (
    period_start TEXT NOT NULL,
    period_end TEXT NOT NULL,
    snapshot_date TEXT NOT NULL,
    install_user_count INTEGER NOT NULL,
    paid_install_user_count INTEGER NOT NULL,
    organic_install_user_count INTEGER NOT NULL,
    unknown_install_user_count INTEGER NOT NULL,
    payer_user_count INTEGER NOT NULL,
    transaction_count INTEGER NOT NULL,
    ad_spend_amount REAL NOT NULL,
    purchase_revenue_usd REAL NOT NULL,
    payer_conversion_rate REAL,
    arpu_snapshot REAL,
    arppu_snapshot REAL,
    cpi_paid REAL,
    cpp_paid REAL,
    roas_snapshot REAL,
    recovery_gap_usd REAL
);

CREATE TABLE ads_channel_recovery_daily (
    stat_date TEXT NOT NULL,
    acquisition_channel TEXT NOT NULL,
    device_platform TEXT NOT NULL,
    snapshot_date TEXT NOT NULL,
    ad_spend_amount REAL NOT NULL,
    install_user_count INTEGER NOT NULL,
    payer_user_count INTEGER NOT NULL,
    transaction_count INTEGER NOT NULL,
    purchase_revenue_usd REAL NOT NULL,
    payer_conversion_rate REAL,
    arpu_snapshot REAL,
    arppu_snapshot REAL,
    cpi_paid REAL,
    cpp_paid REAL,
    roas_snapshot REAL,
    recovery_gap_usd REAL,
    recovery_status TEXT NOT NULL,
    PRIMARY KEY (stat_date, acquisition_channel, device_platform)
);

CREATE TABLE ads_channel_recovery_period (
    acquisition_channel TEXT NOT NULL,
    device_platform TEXT NOT NULL,
    snapshot_date TEXT NOT NULL,
    ad_spend_amount REAL NOT NULL,
    install_user_count INTEGER NOT NULL,
    payer_user_count INTEGER NOT NULL,
    transaction_count INTEGER NOT NULL,
    purchase_revenue_usd REAL NOT NULL,
    payer_conversion_rate REAL,
    arpu_snapshot REAL,
    arppu_snapshot REAL,
    cpi_paid REAL,
    cpp_paid REAL,
    roas_snapshot REAL,
    recovery_gap_usd REAL,
    recovery_status TEXT NOT NULL,
    PRIMARY KEY (acquisition_channel, device_platform, snapshot_date)
);

CREATE TABLE ads_data_quality_monitor (
    check_name TEXT PRIMARY KEY,
    observed_value TEXT NOT NULL,
    expected_value TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('PASS', 'FAIL')),
    checked_at TEXT NOT NULL
);

CREATE INDEX idx_dim_user_install_channel_device
    ON dim_user (install_date, acquisition_channel, device_platform);
CREATE INDEX idx_fact_purchase_user
    ON fact_purchase (user_id);
CREATE INDEX idx_fact_purchase_snapshot
    ON fact_purchase (snapshot_date);
CREATE INDEX idx_fact_spend_date_channel_device
    ON fact_ad_spend (spend_date, ad_platform, device_platform);
