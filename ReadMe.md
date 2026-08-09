# SLA Breach Risk Prediction & Automated Alert System

<p align="center">
  <img src="./snaps/pg-1.png" alt="Home Page" width="800"/>
</p>

## Project Overview

This project presents an **end-to-end delivery analytics and AI automation solution** built to monitor **last-mile delivery SLA compliance, detect high-risk orders before they breach, and deliver AI-generated alert summaries** for an e-commerce logistics operation.

The solution combines:
- **SQL-based SLA and risk-scoring pipeline**
- **Python-based data loading (ETL)**
- **AI alert automation via n8n and Google Gemini**
- **Interactive Power BI dashboarding**

---

## Business Problem

In an e-commerce marketplace, thousands of orders move through the delivery pipeline daily. Operations teams currently work **reactively**: by the time a delivery misses its promised date, the customer has already had a bad experience and the damage is done.

Key questions this project answers:

- Which orders are at risk of breaching their promised delivery date before it actually happens?
- What fraction of deliveries are currently on time vs. late?
- Which orders need immediate attention vs. just routine monitoring?
- Which sellers have the weakest on-time delivery track record?
- Can alerting be automated so nothing falls through the cracks?

---

## Project Objectives

- Calculate SLA breach status for every delivered order from raw transaction data
- Build a **rule-based risk score** classifying every order into 4 risk tiers
- Identify high-risk orders in real time using SQL logic on delivery proximity and breach history
- Automate a recurring **AI alert pipeline** that generates a plain-language summary for each high-risk order
- Deliver an interactive **Power BI dashboard** for the operations team

---

## Tech Stack

- **SQL (MySQL)** — Schema design, SLA breach calculation, risk scoring
- **Python** — Data loading / ETL (pandas, SQLAlchemy, mysql-connector)
- **n8n** — Workflow automation and AI orchestration
- **Google Gemini API** — AI-generated order risk alert summaries
- **Power BI** — Dashboard and reporting layer

---

## Dataset Information

**Primary Dataset:** Olist Brazilian E-Commerce Dataset (Kaggle)
Real-world order, customer, seller, and item-level data with genuine purchase and delivery timestamps.

**Tables Used (4 raw CSVs):**

| Table | Key Columns | Purpose |
|---|---|---|
| orders | order_id, purchase timestamp, estimated/actual delivery date | Core delivery timing data |
| customers | customer_id, customer_city, customer_state | Customer location |
| sellers | seller_id, seller_city, seller_state | Seller/warehouse location |
| order_items | order_id, seller_id, price, freight_value | Links sellers to orders |

> **Note:** Analysis is restricted to delivered orders only (`order_delivered_customer_date IS NOT NULL`) — 96,476 of 99,441 total orders qualify, since cancelled/undelivered orders have no actual delivery date to compare against the SLA.

---

# Workflow

## 1) SQL — Database Schema & SLA Analysis Pipeline

An 8-table MySQL schema (`olist_sla_db`) was built, separating raw source data from derived analysis tables.

### Schema Architecture

| Table | Description |
|---|---|
| raw_orders | Direct copy of order-level CSV data |
| raw_customers | Direct copy of customer location data |
| raw_sellers | Direct copy of seller location data |
| raw_order_items | Direct copy of order line-item data |
| sla_analysis | Calculated delivery days & breach flag per order |
| risk_predictions | 4-tier risk score per order |
| alerts_log | Generated alerts (rule-based + AI-generated) |
| seller_performance | Seller-level SLA compliance rollup |

### SLA Breach Calculation

```sql
delivery_days_actual   = DATEDIFF(actual_delivery_date, order_purchase_timestamp)
delivery_days_expected = DATEDIFF(estimated_delivery_date, order_purchase_timestamp)
sla_breach_flag        = IF(actual_delivery_date > estimated_delivery_date, 1, 0)
days_late               = DATEDIFF(actual_delivery_date, estimated_delivery_date)
```

**Result across 96,476 delivered orders:**

| Status | Orders | % |
|---|---|---|
| On-time | 89,941 | 93.23% |
| Late (SLA Breach) | 6,535 | 6.77% |

### Risk Scoring Logic

Each order is scored using rule-based SQL logic and classified into a risk tier:

```sql
CASE
    WHEN sla_breach_flag = 1 THEN 0.85                              -- Already breached
    WHEN delivery_days_actual >= delivery_days_expected THEN 0.65   -- Near deadline
    WHEN delivery_days_expected > 10 THEN 0.45                      -- Long-distance delivery
    ELSE 0.25                                                        -- Standard risk
END
```

| Risk Level | Orders | % | Avg Risk Score |
|---|---|---|---|
| Critical | 6,543 | 6.71% | 0.85 |
| High | 1,296 | 1.33% | 0.65 |
| Medium | 86,428 | 88.60% | 0.45 |
| Low | 3,278 | 3.36% | 0.25 |

### Seller Performance Rollup

```sql
SELECT
    seller_id,
    COUNT(DISTINCT order_id) AS total_orders,
    COUNT(DISTINCT CASE WHEN sla_breach_flag = 0 THEN order_id END) AS on_time_deliveries,
    ROUND(100 * COUNT(DISTINCT CASE WHEN sla_breach_flag = 0 THEN order_id END)
        / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS sla_compliance_rate
FROM (...)
GROUP BY seller_id;
```

> **Note:** `COUNT(DISTINCT order_id)` is used deliberately — joining `order_items` to `sla_analysis` produces one row per item, not per order, so a plain `COUNT(*)` would double-count orders with multiple items.

**3,095 sellers** profiled with individual SLA compliance rates.

---

## 2) Python — Data Loading (ETL)

Raw CSVs are loaded into MySQL using pandas and SQLAlchemy rather than manual import, to handle the full ~99K-row orders table and related tables reliably.

```python
import pandas as pd
from sqlalchemy import create_engine

engine = create_engine('mysql+pymysql://root:PASSWORD@localhost/olist_sla_db')

orders_df = pd.read_csv("data/olist_orders_dataset.csv")
orders_df.to_sql('raw_orders', con=engine, if_exists='append', index=False, chunksize=1000)
```

A separate script queries `risk_predictions` for the current highest-risk orders and prints a console-based alert summary — an earlier, non-automated version of the alerting logic later moved into n8n.

---

## 3) n8n — AI Alert Automation Pipeline

<p align="center">
  <img src="./snaps/workflow.png" alt="n8n Workflow" width="1000"/>
</p>

An **n8n automation workflow** runs every 6 hours and processes the current highest-risk orders through Google's Gemini AI.

### Workflow Nodes

| Node | Type | What it Does |
|---|---|---|
| 1 | Schedule Trigger | Fires every 6 hours |
| 2 | Execute SQL Query | Fetches top 10 Critical/High risk orders from MySQL |
| 3 | Loop Over Items | Iterates over each flagged order |
| 4 | HTTP Request | Calls Google Gemini API with order risk details |
| 5 | Execute SQL Query | Writes AI-generated alert text back into `alerts_log` |

### AI Prompt Structure

For each high-risk order, Gemini receives: order ID, risk level, primary risk factor, and delivery days actual vs. expected — and returns a natural-language alert summary an operations analyst can act on directly, e.g.:

> *"Order 0005a1a1728c9d785b8e2b08b904576c is at high risk due to its proximity to the delivery deadline. Immediate action is required to ensure the order arrives within the expected ten-day window."*

> **Design Decision:** Risk scoring itself stays as deterministic SQL logic — explainable, auditable, and stable. The AI layer is used only for the human-readable summary and recommended action text, where language generation adds real value over a fixed template.

---

## 4) Power BI Dashboard

<p align="center">
  <img src="./snaps/pg-1.png" alt="Dashboard Overview" width="800"/>
</p>

### Page 1 – Home

<p align="center">
  <img src="./snaps/pg-1.png" width="800"/>
</p>

- Introduces the problem: reactive SLA monitoring vs. proactive early detection
- Sets up the story the rest of the dashboard follows

---

### Page 2 – Delivery Health Snapshot

<p align="center">
  <img src="./snaps/pg-2.png" width="800"/>
</p>

- High-level KPIs: total orders, SLA compliance %, critical alerts, average risk score
- Risk-level distribution donut chart
- Seller location map to identify geographic delivery hotspots

---

### Page 3 – Why Are Deliveries Breaching?

<p align="center">
  <img src="./snaps/pg-3.png" width="800"/>
</p>

- Breaks down the primary risk factors driving breaches (already breached, near deadline, long distance)
- Compares delivery day patterns across risk tiers

---

### Page 4 – AI Diagnosis

<p align="center">
  <img src="./snaps/pg-4.png" width="800"/>
</p>

- Summarizes AI-generated insights for the highest-risk orders
- Highlights affected categories, states, and sellers

---

### Page 5 – Order Drill-Down

<p align="center">
  <img src="./snaps/pg-5.png" width="800"/>
</p>

- Searchable order-level view
- Displays risk score, delivery days, and AI-generated alert text per order
- Supports targeted follow-up on individual high-risk orders

---

# Key Findings

## Finding 1: A Small Fraction of Orders Drive Most Operational Risk
Only 6.71% of orders are Critical and 1.33% are High risk — but together they represent nearly 8,000 orders operations teams should be actively monitoring, out of 96,476 total.

## Finding 2: Breach Rate Is Low but Not Negligible
93.23% on-time performance is strong, but the remaining 6.77% (6,535 orders) represents a meaningful volume of customer-impacting delays at this scale.

## Finding 3: Seller Performance Varies Widely
Individual seller SLA compliance rates range across the full spectrum — some sellers maintain 100% on-time delivery while others fall well below the platform average, making seller-level accountability a clear lever for improvement.

## Finding 4: Automated AI Alerts Reduce Manual Review Time
Converting structured risk scores into plain-language alerts via Gemini removes the need for an analyst to manually interpret raw risk tables — alerts are generated and logged automatically every 6 hours.

---

# Key Analytical Decisions

- **Delivered orders only:** Orders without an actual delivery date (cancelled, unavailable, in-transit) are excluded from SLA analysis since there's no outcome to compare.
- **Rule-based risk scoring over ML:** Given project scope, risk scoring uses explainable, auditable SQL logic rather than a trained model — a deliberate choice to prioritize a working end-to-end pipeline first.
- **`COUNT(DISTINCT order_id)` in seller rollups:** Prevents double-counting caused by the one-to-many relationship between orders and order items.
- **`NULLIF()` in compliance rate calculations:** Prevents divide-by-zero errors for sellers with no qualifying orders.
- **AI used only for summary generation, not scoring:** Keeps the risk classification deterministic and reproducible, while still gaining the benefit of natural-language alerts.

---

# Business Recommendations

- Prioritize the ~6,500 Critical-risk orders for proactive customer communication before the delivery window closes
- Use seller-level SLA compliance data to identify underperforming sellers for operational review
- Extend the automated alert pipeline to notify via email/Slack in addition to the database log
- Evolve the current rule-based risk score into a trained ML classifier once sufficient labeled outcome data is available
- Add real-time carrier and traffic data to improve risk scoring accuracy beyond static delivery-day thresholds

---

# Challenges Faced

## 1) Duplicate Row Inflation in Seller Metrics
Joining `order_items` (which has multiple rows per order) directly into seller-level aggregation caused `on_time_deliveries` to exceed `total_orders` for some sellers, briefly producing a 1500% compliance rate and triggering a `DECIMAL(5,2)` out-of-range error in MySQL. Fixed by deduplicating on `order_id` before aggregating.

## 2) AI Model Deprecation Mid-Project
Multiple free-tier LLM models (Groq's LLaMA 3.1/Mixtral, an initial Gemini model) were deprecated or hit quota limits during development. Required iterating through providers and model versions to find a stable, working integration.

## 3) n8n Node Data Referencing
Data inserted from the Loop node initially referenced the wrong upstream node, causing `order_id` and `risk_level` to insert as `undefined` into `alerts_log`. Fixed by explicitly referencing the original query node using n8n's `$('Node Name').item.json.field` syntax.

---

# Outcome

This project demonstrates how **SQL-based risk engineering, Python ETL, AI workflow automation, and BI dashboarding** can be combined into a cohesive, real-world delivery intelligence system.

It showcases the ability to:
- Design a relational schema separating raw and derived data
- Build interpretable, business-justified risk scoring using SQL
- Automate AI-driven alert generation at scale using modern workflow tools
- Debug real data-integrity issues (duplicate joins, type overflow, API changes)
- Deliver a decision-support dashboard for non-technical operations stakeholders

---

<p align="center">
  Built with SQL · Python · n8n · Google Gemini API · Power BI
</p>
