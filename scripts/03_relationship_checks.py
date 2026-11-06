from pathlib import Path
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"


def find_file(keyword):
    return next(p for p in RAW.iterdir()
                if keyword in p.name.lower() and p.suffix.lower() in {".csv", ".tsv"})


def read_table(path):
    sep = "\t" if path.suffix.lower() == ".tsv" else ","
    return pd.read_csv(path, sep=sep, encoding="utf-8-sig")


users = read_table(find_file("user_source"))
purchases = read_table(find_file("purchases"))

purchases["date"] = pd.to_datetime(purchases["date"])
users["install_date"] = pd.to_datetime(users["install_date"])

source_ids = set(users["user_id"])
purchase_ids = set(purchases["user_id"])

print("购买用户数:", len(purchase_ids))
print("购买表中不在用户来源表的 user_id 数:", len(purchase_ids - source_ids))
print("交易日期范围:", purchases["date"].min(), purchases["date"].max())
print("交易总金额:", purchases["value_in_USD"].sum())
print("每用户交易次数分布:")
print(purchases.groupby("user_id").size().value_counts().sort_index())
print("每用户 ltv 唯一值数量分布:")
print(purchases.groupby("user_id")["ltv"].nunique().value_counts().sort_index())
print("ltv 小于单笔购买金额的记录数:", (purchases["ltv"] < purchases["value_in_USD"]).sum())

check = purchases.merge(
    users[["user_id", "install_date", "type"]],
    on="user_id",
    how="left",
    validate="many_to_one",
)
check["snapshot_lag_days"] = (check["date"] - check["install_date"]).dt.days

print("购买用户安装来源分布:")
print(check.drop_duplicates("user_id")["type"].value_counts(dropna=False))
print("从安装到固定交易日期的天数统计:")
print(check["snapshot_lag_days"].describe())
print("负天数记录数:", (check["snapshot_lag_days"] < 0).sum())