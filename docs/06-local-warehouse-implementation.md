# 本地演示库实现说明

## 1. 为什么需要演示库

数据产品经理不负责生产建表，但需要验证以下逻辑能否落地：

- 表粒度是否与现实业务一致；
- 主键和外键是否成立；
- 指标计算是否会造成重复计数；
- 指标字典中的公式能否在 SQL 中复现；
- 数据质量门槛是否可执行。

因此，本演示库用于面试时展示数据链路思维，不用于冒充生产级数据开发交付。

## 2. 技术选择

- 数据库：SQLite，Python 标准库自带；
- 数据加工：SQL；
- 输入加载：Python + pandas；
- 输出：一个可查询的 `data/bi_project.db`。

SQLite 适合单机作品集，不需要额外部署数据库服务。

## 3. 表层级

ODS 表保留原始值；DWD 表使用清洗后的标准字段；DWS 使用统一聚合粒度；ADS 提供业务指标。

## 4. 验收标准

- ODS 行数：广告 60、用户 15,155、购买 1,427。
- DWD 主键必须唯一。
- 购买用户必须全部匹配用户维度。
- 渠道只能使用标准枚举。
- 分组后购买用户数不得大于安装用户数。
- `ltv_raw` 不得参与求和指标。
- 购买金额基线和广告花费基线必须通过质量检查。

## 5. 本地运行

```powershell
python scripts/build_local_warehouse.py
```

成功后可用 Python 标准库查询：

```python
import sqlite3
import pandas as pd

conn = sqlite3.connect("data/bi_project.db")
print(pd.read_sql_query(
    "SELECT * FROM ads_channel_recovery_period",
    conn,
).to_string(index=False))
```
