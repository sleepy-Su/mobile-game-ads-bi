from pathlib import Path
import pandas as pd

pd.set_option("display.max_columns", 100)
pd.set_option("display.width", 180)
pd.set_option("display.max_rows", 200)

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "data" / "raw"
files = sorted([
    *RAW_DIR.rglob("*.csv"),
    *RAW_DIR.rglob("*.tsv"),
])


def read_csv(path):
    separator = "\t" if path.suffix.lower() == ".tsv" else ","
    for encoding in ("utf-8-sig", "latin-1"):
        try:
            return pd.read_csv(path, sep=separator, encoding=encoding)
        except UnicodeDecodeError:
            continue
    raise ValueError(f"无法识别文件编码: {path}")


for path in files:
    df = read_csv(path)
    print("\n" + "=" * 100)
    print(f"文件: {path.name} | 行数: {len(df):,} | 列数: {df.shape[1]}")

    profile = pd.DataFrame({
        "dtype": df.dtypes.astype(str),
        "non_null": df.notna().sum(),
        "null_count": df.isna().sum(),
        "null_pct": (df.isna().mean() * 100).round(2),
        "unique_non_null": df.nunique(dropna=True),
    })
    print("\n字段概览：")
    print(profile.to_string())

    print(f"\n完全重复行: {df.duplicated().sum():,}")
    print("\n前 5 行：")
    print(df.head().to_string(index=False))

    print("\n数值字段统计：")
    numeric = df.select_dtypes(include="number")
    print(numeric.describe().T.to_string() if not numeric.empty else "无数值字段")

    print("\n类别字段高频值：")
    for col in df.columns:
        values = df[col].dropna()
        if df[col].nunique(dropna=True) <= 30:
            print(f"\n[{col}]")
            print(values.value_counts().head(10).to_string())

    print("\n主键候选检查：")
    for col in df.columns:
        low = col.lower()
        if "id" in low or "user" in low:
            non_null = df[col].dropna()
            print(
                f"{col}: 非空={len(non_null):,}, "
                f"唯一值={non_null.nunique():,}, "
                f"重复非空值={non_null.duplicated().sum():,}"
            )

    print("\n日期字段解析检查：")
    for col in df.columns:
        low = col.lower()
        if "date" in low or "time" in low:
            parsed = pd.to_datetime(df[col], errors="coerce")
            print(f"{col}: 可解析={parsed.notna().sum():,}, 不可解析={parsed.isna().sum():,}")