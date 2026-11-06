from __future__ import annotations

import argparse
import sqlite3
from datetime import datetime, timezone
from pathlib import Path

import pandas as pd


def find_file(directory: Path, keyword: str) -> Path:
    matches = [
        path
        for path in directory.iterdir()
        if keyword in path.name.lower() and path.suffix.lower() in {".csv", ".tsv"}
    ]
    if len(matches) != 1:
        raise FileNotFoundError(
            f"Expected one file containing {keyword!r} in {directory}, found {len(matches)}"
        )
    return matches[0]


def read_delimited(path: Path, *, dtype=str) -> pd.DataFrame:
    separator = "\t" if path.suffix.lower() == ".tsv" else ","
    return pd.read_csv(
        path,
        sep=separator,
        encoding="utf-8-sig",
        dtype=dtype,
        keep_default_na=False,
    )


def add_audit_columns(frame: pd.DataFrame, source_file: str, batch_id: str) -> pd.DataFrame:
    audited = frame.copy()
    audited["source_file"] = source_file
    audited["ingest_batch_id"] = batch_id
    audited["ingested_at"] = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
    return audited


def build(project_root: Path) -> Path:
    raw_dir = project_root / "data" / "raw"
    processed_dir = project_root / "data" / "processed"
    sql_dir = project_root / "sql"
    db_path = project_root / "data" / "bi_project.db"

    schema_sql = (sql_dir / "00_create_schema.sql").read_text(encoding="utf-8")
    build_sql = (sql_dir / "01_build_dws_ads.sql").read_text(encoding="utf-8")
    batch_id = datetime.now(timezone.utc).strftime("batch_%Y%m%dT%H%M%SZ")

    ad_spend_raw = find_file(raw_dir, "ad_spend")
    user_source_raw = find_file(raw_dir, "user_source")
    purchases_raw = find_file(raw_dir, "purchases")

    ods_ad_spend = add_audit_columns(
        read_delimited(ad_spend_raw), ad_spend_raw.name, batch_id
    )
    ods_user_source = add_audit_columns(
        read_delimited(user_source_raw), user_source_raw.name, batch_id
    )
    ods_purchases = add_audit_columns(
        read_delimited(purchases_raw), purchases_raw.name, batch_id
    )

    dim_user = read_delimited(processed_dir / "dim_user.csv")
    fact_ad_spend = read_delimited(processed_dir / "fact_ad_spend.csv")
    fact_purchase = read_delimited(processed_dir / "fact_purchase.csv")

    dim_user["source_channel_missing_flag"] = dim_user[
        "source_channel_missing_flag"
    ].astype(int)

    fact_ad_spend["ad_spend_amount"] = fact_ad_spend["ad_spend_amount"].astype(float)
    fact_purchase["purchase_amount_usd"] = fact_purchase[
        "purchase_amount_usd"
    ].astype(float)
    fact_purchase["ltv_raw"] = fact_purchase["ltv_raw"].astype(float)

    if db_path.exists():
        db_path.unlink()

    with sqlite3.connect(db_path) as connection:
        connection.execute("PRAGMA foreign_keys = ON")
        connection.executescript(schema_sql)

        ods_ad_spend.to_sql("ods_ad_spend", connection, if_exists="append", index=False)
        ods_user_source.to_sql(
            "ods_user_source", connection, if_exists="append", index=False
        )
        ods_purchases.to_sql(
            "ods_purchases", connection, if_exists="append", index=False
        )

        connection.executemany(
            "INSERT INTO dim_channel VALUES (?, ?, ?)",
            [
                ("organic", "自然量", 0),
                ("facebook_ads", "Facebook 广告", 1),
                ("google_ads", "Google 广告", 1),
                ("tiktok_ads", "TikTok 广告", 1),
                ("unknown", "未知来源", 0),
            ],
        )
        dim_user.to_sql("dim_user", connection, if_exists="append", index=False)
        fact_ad_spend.to_sql(
            "fact_ad_spend", connection, if_exists="append", index=False
        )
        fact_purchase.to_sql(
            "fact_purchase", connection, if_exists="append", index=False
        )

        connection.executescript(build_sql)
        connection.commit()

        failures = pd.read_sql_query(
            "SELECT check_name, observed_value, expected_value "
            "FROM ads_data_quality_monitor WHERE status = 'FAIL'",
            connection,
        )
        if not failures.empty:
            raise RuntimeError(
                "Data quality checks failed:\n" + failures.to_string(index=False)
            )

        table_counts = pd.read_sql_query(
            """
            SELECT 'ods_ad_spend' AS table_name, COUNT(*) AS row_count FROM ods_ad_spend
            UNION ALL
            SELECT 'ods_user_source', COUNT(*) FROM ods_user_source
            UNION ALL
            SELECT 'ods_purchases', COUNT(*) FROM ods_purchases
            UNION ALL
            SELECT 'dim_user', COUNT(*) FROM dim_user
            UNION ALL
            SELECT 'fact_ad_spend', COUNT(*) FROM fact_ad_spend
            UNION ALL
            SELECT 'fact_purchase', COUNT(*) FROM fact_purchase
            UNION ALL
            SELECT 'ads_channel_recovery_period', COUNT(*) FROM ads_channel_recovery_period
            UNION ALL
            SELECT 'ads_data_quality_monitor', COUNT(*) FROM ads_data_quality_monitor
            """,
            connection,
        )

        print("Warehouse build completed:", db_path)
        print("\nTable counts:")
        print(table_counts.to_string(index=False))
        print("\nQuality checks:")
        quality = pd.read_sql_query(
            "SELECT check_name, observed_value, expected_value, status "
            "FROM ads_data_quality_monitor ORDER BY check_name",
            connection,
        )
        print(quality.to_string(index=False))

    return db_path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--project-root",
        type=Path,
        default=Path(__file__).resolve().parents[1],
        help="Directory containing data/ and sql/",
    )
    args = parser.parse_args()
    build(args.project_root.resolve())


if __name__ == "__main__":
    main()
