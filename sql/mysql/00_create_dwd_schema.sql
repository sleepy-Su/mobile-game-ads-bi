CREATE DATABASE IF NOT EXISTS bi_game_analytics
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE bi_game_analytics;

DROP TABLE IF EXISTS fact_purchase;
DROP TABLE IF EXISTS fact_ad_spend;
DROP TABLE IF EXISTS dim_user;
DROP TABLE IF EXISTS dim_channel;

CREATE TABLE dim_channel (
    acquisition_channel VARCHAR(32) PRIMARY KEY,
    channel_name_cn VARCHAR(64) NOT NULL,
    is_paid TINYINT NOT NULL,
    CONSTRAINT chk_dim_channel_is_paid CHECK (is_paid IN (0, 1))
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4;

INSERT INTO dim_channel (acquisition_channel, channel_name_cn, is_paid)
VALUES
    ('organic', '自然量', 0),
    ('facebook_ads', 'Facebook 广告', 1),
    ('google_ads', 'Google 广告', 1),
    ('tiktok_ads', 'TikTok 广告', 1),
    ('unknown', '未知来源', 0)
ON DUPLICATE KEY UPDATE
    channel_name_cn = VALUES(channel_name_cn),
    is_paid = VALUES(is_paid);

CREATE TABLE dim_user (
    user_id VARCHAR(64) PRIMARY KEY,
    install_date DATE NOT NULL,
    install_time TIME NOT NULL,
    install_ts DATETIME NOT NULL,
    acquisition_channel VARCHAR(32) NOT NULL,
    acquisition_channel_raw VARCHAR(64),
    source_channel_missing_flag TINYINT NOT NULL,
    app_version VARCHAR(32) NOT NULL,
    device_platform VARCHAR(16) NOT NULL,
    country VARCHAR(16) NOT NULL,
    CONSTRAINT fk_dim_user_channel
        FOREIGN KEY (acquisition_channel)
        REFERENCES dim_channel (acquisition_channel),
    CONSTRAINT chk_dim_user_missing_flag
        CHECK (source_channel_missing_flag IN (0, 1)),
    INDEX idx_dim_user_install_channel_device
        (install_date, acquisition_channel, device_platform)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4;

CREATE TABLE fact_ad_spend (
    campaign_id VARCHAR(64) PRIMARY KEY,
    campaign_name VARCHAR(128) NOT NULL,
    ad_platform VARCHAR(32) NOT NULL,
    spend_date DATE NOT NULL,
    ad_spend_amount DECIMAL(18, 4) NOT NULL,
    spend_currency_assumed CHAR(3) NOT NULL,
    geo_location VARCHAR(16) NOT NULL,
    device_platform VARCHAR(16) NOT NULL,
    CONSTRAINT fk_fact_ad_spend_channel
        FOREIGN KEY (ad_platform)
        REFERENCES dim_channel (acquisition_channel),
    CONSTRAINT chk_fact_ad_spend_amount
        CHECK (ad_spend_amount >= 0),
    INDEX idx_fact_spend_date_channel_device
        (spend_date, ad_platform, device_platform)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4;

CREATE TABLE fact_purchase (
    transaction_id VARCHAR(64) PRIMARY KEY,
    user_id VARCHAR(64) NOT NULL,
    snapshot_date DATE NOT NULL,
    purchase_amount_usd DECIMAL(18, 4) NOT NULL,
    ltv_raw DECIMAL(18, 4),
    ltv_semantics_status VARCHAR(32) NOT NULL,
    CONSTRAINT fk_fact_purchase_user
        FOREIGN KEY (user_id)
        REFERENCES dim_user (user_id),
    CONSTRAINT chk_fact_purchase_amount
        CHECK (purchase_amount_usd >= 0),
    INDEX idx_fact_purchase_user (user_id),
    INDEX idx_fact_purchase_snapshot (snapshot_date)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4;

-- Data import order in DataGrip:
-- 1. dim_user.csv
-- 2. fact_ad_spend.csv
-- 3. fact_purchase.csv
--
-- For all files:
-- - first row is header
-- - comma delimiter
-- - UTF-8 encoding
-- - map fields by column name
-- Do not import dim_channel from CSV; its seed rows are inserted above.
