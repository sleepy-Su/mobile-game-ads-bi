from pathlib import Path
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
OUT = ROOT / "data" / "processed"
OUT.mkdir(parents=True, exist_ok=True)


def find_file(keyword):
    return next(p for p in RAW.iterdir()
                if keyword in p.name.lower() and p.suffix.lower() in {".csv", ".tsv"})


def read_table(path):
    sep = "\t" if path.suffix.lower() == ".tsv" else ","
    return pd.read_csv(path, sep=sep, encoding="utf-8-sig")


channel_map = {
    "Facebook Ads": "facebook_ads",
    "Google Ads": "google_ads",
    "TikTok Ads": "tiktok_ads",
    "Tik Tok Ads": "tiktok_ads",
    "organic": "organic",
}


def standardize_channel(series):
    return series.astype("string").str.strip().replace(channel_map).fillna("unknown")


users = read_table(find_file("user_source"))
spend = read_table(find_file("ad_spend"))
purchases = read_table(find_file("purchases"))

install_date = pd.to_datetime(users["install_date"])
dim_user = pd.DataFrame({
    "user_id": users["user_id"].astype(str).str.strip(),
    "install_date": install_date.dt.strftime("%Y-%m-%d"),
    "install_time": users["install_time"].astype(str),
    "install_ts": pd.to_datetime(
        users["install_date"] + " " + users["install_time"]
    ).dt.strftime("%Y-%m-%d %H:%M:%S"),
    "acquisition_channel": standardize_channel(users["type"]),
    "acquisition_channel_raw": users["type"].astype("string"),
    "source_channel_missing_flag": users["type"].isna().astype(int),
    "app_version": users["version"].astype(str).str.strip(),
    "device_platform": users["platform"].astype(str).str.strip().str.lower(),
    "country": users["country"].astype(str).str.strip(),
})

fact_spend = pd.DataFrame({
    "campaign_id": spend["campaign_id"].astype(str).str.strip(),
    "campaign_name": spend["campaign_name"].astype(str).str.strip(),
    "ad_platform": standardize_channel(spend["ad_platform"]),
    "spend_date": pd.to_datetime(spend["date"]).dt.strftime("%Y-%m-%d"),
    "ad_spend_amount": spend["ad_spend"].astype(float),
    "spend_currency_assumed": "USD",
    "geo_location": spend["geo_location"].astype(str).str.strip(),
    "device_platform": spend["platform"].astype(str).str.strip().str.lower(),
})

fact_purchase = pd.DataFrame({
    "transaction_id": purchases["transaction_id"].astype(str).str.strip(),
    "user_id": purchases["user_id"].astype(str).str.strip(),
    "snapshot_date": pd.to_datetime(purchases["date"]).dt.strftime("%Y-%m-%d"),
    "purchase_amount_usd": purchases["value_in_USD"].astype(float),
    "ltv_raw": purchases["ltv"].astype(float),
    "ltv_semantics_status": "unconfirmed_excluded",
})

assert len(dim_user) == 15_155 and dim_user["user_id"].is_unique
assert len(fact_spend) == 60 and fact_spend["campaign_id"].is_unique
assert len(fact_purchase) == 1_427 and fact_purchase["transaction_id"].is_unique
assert set(fact_purchase["user_id"]).issubset(set(dim_user["user_id"]))
assert dim_user["acquisition_channel"].notna().all()
assert fact_spend["ad_platform"].notna().all()

dim_user.to_csv(OUT / "dim_user.csv", index=False, encoding="utf-8-sig")
fact_spend.to_csv(OUT / "fact_ad_spend.csv", index=False, encoding="utf-8-sig")
fact_purchase.to_csv(OUT / "fact_purchase.csv", index=False, encoding="utf-8-sig")

print("清洗完成，三项数量与主键校验均通过。")
print("输出目录:", OUT)