# 手游广告投放回收与付费转化 BI 分析

一个面向**内部 BI / 数据产品岗位**的作品集项目。项目基于 Kaggle 手游营销数据，完成业务问题拆解、指标口径设计、ODS 至 ADS 数仓分层、SQL 跨层验数、BI 看板 PRD，并在 Quick BI 中完成真实看板。

本项目不是机器学习竞赛，不训练用户流失、付费或收入预测模型。重点展示的是：业务指标如何定义、数据链路如何设计、口径如何验数，以及如何把数据结果转化为业务可用的看板。

## 看板成品

![手游广告投放回收分析总览](docs/images/quickbi/01-dashboard-overview.png)

## 项目定位

| 项目项 | 内容 |
|---|---|
| 目标岗位 | 内部 BI 数据产品、数据分析产品、业务数据产品 |
| 业务场景 | 手游付费广告投放、用户安装、付费转化与快照回收分析 |
| 数据规模 | `15,155` 名安装用户、`1,427` 笔交易、`60` 条广告花费记录 |
| 核心产出 | 指标字典、数仓分层、SQL 验数、BI PRD、Quick BI 看板 |
| 技术工具 | Python、pandas、SQL、SQLite、DataGrip、Quick BI、Markdown |
| 项目边界 | 不做分类、回归、调参和模型评估；不把快照收入等同于长期 LTV |

## 业务问题

游戏业务通过 Facebook Ads、Google Ads、TikTok Ads 和自然量获得用户。运营和投放团队需要判断：

- 不同广告渠道和设备平台的拉新效率如何。
- 安装用户是否能够转化为付费用户。
- 广告花费带来了多少快照购买收入。
- 哪些渠道平台组合需要重点观察。
- 当前数据是否足以支持成本与回收结论。

项目以内部 BI 数据产品的工作方式推进，围绕“指标是否可信、数据能否对账、看板能否支持业务判断”展开，而不是追求复杂算法。

## 项目亮点

- 基于 `15,155` 名安装用户、`1,427` 笔购买交易和 `60` 条广告花费记录完成全流程分析。
- 设计 ODS、DWD、DWS、ADS 四层数据链路，统一渠道、日期、金额和用户粒度。
- 建立原子指标、衍生指标和复合指标的统计口径。
- 使用 SQL 完成主键、关联完整性、错误关联和跨层总量验数。
- 发现用户表直接关联广告花费表会把 `20,000 USD` 放大为 `2,126,800 USD`，据此建立“先分粒度聚合，再关联”的规则。
- 识别 `208` 个广告渠道用户缺少花费匹配记录，并将其纳入数据质量说明和看板提示。
- 面向游戏运营和投放人员设计看板模块、刷新回刷、告警规则和墨刀文字原型。
- 在 Quick BI 中实现全局筛选、8 个核心指标卡、渠道平台交叉表、用户与付费趋势、花费收入双轴图和指标口径说明。

## 核心数据结果

### 全量业务

| 指标 | 结果 |
|---|---:|
| 安装用户 | 15,155 |
| 付费用户 | 1,378 |
| 交易笔数 | 1,427 |
| 总购买收入 | 1,855.10 USD |
| 全量付费转化率 | 9.0927% |
| 全量 ARPU | 0.122408 USD |
| 全量 ARPPU | 1.346226 USD |

### 广告渠道

| 指标 | 结果 |
|---|---:|
| 广告花费 | 20,000.00 USD |
| 广告渠道安装用户 | 6,342 |
| 广告渠道付费用户 | 622 |
| 广告渠道交易笔数 | 642 |
| 广告渠道快照收入 | 834.60 USD |
| 付费转化率 | 9.8076% |
| CPI | 3.153579 USD |
| CPP | 32.154341 USD |
| ROAS | 4.1730% |
| 回收差额 | -19,165.40 USD |

其中：

- CPI（Cost per Install，单安装成本）。
- CPP（Cost per Payer，单付费用户获取成本）。
- ROAS（Return on Ad Spend，广告花费回报）。
- 收入均为截至快照日期 `2024-08-31` 的购买收入。

## 主要业务发现

- TikTok Android 的付费转化率、CPP 和 ROAS 在六个渠道平台组合中表现相对较好，但安装规模较小。
- Facebook iOS 和 TikTok iOS 的付费用户获取成本较高。
- Google Ads 整体表现较均衡，Google iOS 的 ROAS 高于 Facebook iOS。
- 六个广告渠道平台组合均处于 `partial_recovery`，当前快照收入尚未覆盖广告花费。
- 自然量贡献约 58.05% 的安装用户和约 54.80% 的购买收入，但项目没有自然量获客成本，不能与广告渠道计算相同的成本效率。
- 所有渠道结论均为描述性分析，不构成预算因果结论。

## 数据产品工作方法

| 步骤 | 本项目对应产物 |
|---|---|
| 明确业务目标 | 业务目标文档、业务方与核心问题 |
| 统一指标语言 | 原子、衍生、复合指标字典与统计口径 |
| 对齐数据粒度 | “安装日期 × 渠道 × 设备平台”聚合后再关联 |
| 设计数据链路 | ODS、DWD、DWS、ADS 四层结构 |
| 验证指标可信度 | SQL 主键、关联完整性、错误关联和跨层对账 |
| 转化业务需求 | BI PRD、刷新回刷、告警和墨刀文字原型 |
| 完成真实看板 | Quick BI 数据集、全局筛选、指标卡、交叉表和趋势图 |

这条顺序体现的是数据产品岗位的核心工作：先确认业务问题，再定义指标和粒度，最后把数据结果交付成可理解、可验数的看板。

## 数据链路

```text
原始 CSV / TSV
    -> ODS：保留原始数据和导入审计字段
    -> DWD：标准化渠道、日期、金额和主键
    -> DWS：按日期、渠道、设备平台聚合
    -> ADS：生成业务指标、回收状态和质量监控
    -> BI 看板 PRD / 墨刀文字原型
    -> Quick BI 数据集与仪表板
```

核心关联原则：

> 用户指标和广告花费必须先分别聚合到“日期 + 渠道 + 设备平台”，再进行关联，避免花费按用户行重复放大。

## 指标体系

项目区分三类指标：

- 原子指标：广告花费、安装用户、付费用户、交易笔数、购买收入。
- 衍生指标：付费转化率、ARPU、ARPPU、CPI、CPP、ROAS。
- 复合指标：回收差额、投放回收状态、花费覆盖匹配率。

每个指标在指标字典中明确统计粒度、时间范围、分子、分母、去重规则和边界条件。

## 数据质量与 SQL 验数

完成以下检查：

- ODS 和 DWD 行数核对。
- 用户、活动和交易主键唯一性检查。
- 购买记录与用户维度的关联完整性检查。
- 渠道枚举合法性检查。
- 收入与广告花费总量复算。
- DWD、DWS、ADS 三层总量对账。
- 渠道和设备平台指标重算。
- 数据质量监控与花费覆盖检查。

关键验数结果：

| 检查项 | 结果 |
|---|---:|
| 正确广告花费 | 20,000 USD |
| 错误直接关联广告花费 | 2,126,800 USD |
| 广告渠道安装用户 | 6,342 |
| 花费匹配用户 | 6,134 |
| 未匹配花费用户 | 208 |
| 花费匹配覆盖率 | 96.72% |

## Quick BI 看板实现

看板定位为面向游戏运营和广告投放人员的内部效率分析工具。实际实现不是静态图片原型，而是可筛选、可查询、可发布的 Quick BI 仪表板。

### 页面模块

- 顶部全局筛选：安装日期、获取渠道、设备平台。
- 快照口径提示：明确投放渠道范围和 ROAS 的统计边界。
- 8 个核心指标卡：花费、安装、付费用户、ROAS、转化率、CPI、CPP、回收差额。
- 渠道 × 平台效率矩阵：定位不同渠道和设备平台的差异。
- 拉新与付费趋势：观察安装用户和付费用户是否同步变化。
- 付费转化率趋势：区分用户规模变化和付费质量变化。
- 花费与快照收入双轴图：观察花费和当前记录收入的走势。
- 核心观察与指标口径：说明统计粒度、指标公式、数据限制和异常现象。

![渠道平台效率与趋势](docs/images/quickbi/02-channel-and-trends.png)

![核心观察与指标口径](docs/images/quickbi/03-metrics-and-data-quality.png)

### 数据集设计

Quick BI 消费的是 ADS 层导出的付费渠道日数据，不在 BI 层重新拼接 ODS 和 DWD。

```text
SQLite / SQL 验数
    -> sql/09_export_quickbi_paid_channel_daily.sql
    -> data/quickbi/quickbi_paid_channel_daily.csv
    -> Quick BI 文件数据源
    -> Quick BI 数据集
    -> 仪表板
```

数据集保留 5 个维度和基础度量，并基于 Quick BI 计算字段实现付费转化率、CPI、CPP、ROAS、ARPU、ARPPU 和回收差额。所有比率指标都使用汇总后的分子与分母重新计算，不对单日比率直接求和或平均。

### 关键设计取舍

- 成本效率指标只分析三类广告渠道，不将没有获客成本的自然量与付费渠道混算 CPI、CPP 和 ROAS。
- ROAS 与回收差额明确标注为 `2024-08-31` 快照值，不表示最终长期回收。
- 筛选器作用于指标卡和图表；“全量范围”观察说明保持静态，并在标题中明确边界。
- 8 月 27 日至 8 月 30 日存在安装但快照付费用户为 0，作为待核查的数据覆盖或转化延迟问题展示，不直接解释为用户不付费。
- Quick BI 在线试用链接可能失效，因此本项目以静态截图和可复现数据文件归档实现结果。

PRD 同时定义了每日 T+1 刷新、历史回刷、数据质量告警、业务指标提醒和墨刀文字原型。

## 核心文档

| 文档 | 内容 |
|---|---|
| [业务目标](docs/01-business-goal.md) | 业务背景、业务方和目标 |
| [原始数据字典](docs/03-original-data-dictionary.md) | 字段、类型、空值、异常和原始字段说明 |
| [数据质量说明](docs/04-data-quality.md) | 清洗规则、脏数据处理和质量风险 |
| [标准指标字典](docs/05-metric-dictionary.md) | 原子、衍生和复合指标口径 |
| [数仓分层设计](docs/06-warehouse-design.md) | ODS、DWD、DWS、ADS 数据链路 |
| [本地数仓实现](docs/06-local-warehouse-implementation.md) | SQLite 演示库和验收标准 |
| [SQL 验数记录](docs/07-sql-validation.md) | 验数过程、结果和口径风险 |
| [BI 看板 PRD](docs/08-bi-dashboard-prd.md) | 页面、指标、刷新、告警和墨刀原型 |
| [项目总结](docs/09-project-summary.md) | 业务洞察、局限 |

## 项目目录

```text
.
├── README.md
├── requirements.txt
├── data/
│   ├── raw/
│   ├── processed/
│   └── quickbi/
│       └── quickbi_paid_channel_daily.csv
├── docs/
│   ├── images/
│   │   └── quickbi/
│   ├── 01-business-goal.md
│   ├── 03-original-data-dictionary.md
│   ├── 04-data-quality.md
│   ├── 05-metric-dictionary.md
│   ├── 06-warehouse-design.md
│   ├── 06-local-warehouse-implementation.md
│   ├── 07-sql-validation.md
│   ├── 08-bi-dashboard-prd.md
│   └── 09-project-summary.md
├── scripts/
│   ├── 03_data_profile.py
│   ├── 03_relationship_checks.py
│   ├── 04_clean_data.py
│   └── build_local_warehouse.py
└── sql/
    ├── 00_create_schema.sql
    ├── 01_build_dws_ads.sql
    ├── 07_metric_validation.sql
    ├── 09_export_quickbi_paid_channel_daily.sql
    └── mysql/
        └── 00_create_dwd_schema.sql
```

## 本地运行

环境要求：

- Python 3.10+
- pandas

创建虚拟环境并安装依赖：

```powershell
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
```

构建本地 SQLite 数据库：

```powershell
python scripts/build_local_warehouse.py
```

脚本会读取：

- `data/raw/` 中的原始 CSV 和 TSV。
- `data/processed/` 中清洗后的 DWD 数据。
- `sql/00_create_schema.sql` 和 `sql/01_build_dws_ads.sql`。

生成：

```text
data/bi_project.db
```

数据库包含 ODS、DWD、DWS、ADS 四层共 15 张表，可用于 DataGrip 或 Python 查询。

## 使用 DataGrip 查询

1. 新建 SQLite 数据源。
2. 选择 `data/bi_project.db`。
3. 打开 `sql/07_metric_validation.sql`。
4. 在 SQL 编辑器中选择 SQLite 数据源。
5. 执行验数 SQL 并对照验数文档中的基准结果。

## 数据来源与许可

数据来源：[Marketing Freemium Game Data](https://www.kaggle.com/datasets/nancyangel/marketing-freemiun-game-data)。

数据集许可为 CC0。项目未使用真实公司数据或保密数据。

## 项目边界

- 不进行用户流失、付费或收入预测。
- 不训练分类、回归或其他机器学习模型。
- 不计算 D1、D7、D30 留存。
- 不计算真实首购周期和复购周期。
- 不计算 CTR、CPC、CPM。
- 不计算完整用户生命周期 LTV。
- 不进行活动级和素材级归因。
- 不将快照期收入等同于长期回收。
- 不声称渠道差异存在因果关系。

## 能力体现

- 业务问题拆解和指标口径设计。
- 维度建模与 ODS、DWD、DWS、ADS 分层。
- SQL 指标计算、关联粒度和跨层验数。
- 数据质量识别和口径风险管理。
- BI 看板需求、刷新回刷、告警和原型设计。
- Quick BI 数据集配置、全局筛选、交叉表、趋势图和仪表板发布。
- 将数据结果转化为业务洞察和可执行建议。
