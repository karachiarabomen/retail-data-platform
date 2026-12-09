# Online Retail Data Platform (ELT Pipeline)

An end-to-end data engineering platform that extracts transactional e-commerce data from a read-only PostgreSQL source (`shop` schema on Supabase), loads it incrementally into a PostgreSQL data warehouse (`retail_staging`), transforms it into an analytics-ready star schema (`analytics`) using **dbt**, and visualizes business KPIs in **Power BI**.

---

## Architecture Overview

```mermaid
flowchart LR
    A[(Source PostgreSQL\nSupabase: shop schema\nRead-Only)] -->|Python Extract\nFull + Incremental Watermarks\nChunked Reads & Retries| B[(Data Warehouse\nretail_staging schema)]
    B -->|dbt Seed & Staging\nstg_* cleaning & deduplication| C[(Data Warehouse\nanalytics Star Schema)]
    C --> D[SQL Business Analysis\n5 Core KPIs]
    C --> E[Power BI Dashboard\nInteractive Reporting]
```

---

## Extract & Load Design (Python)

* **Why Python:** Chosen over managed sync tools for full programmatic control over connection pooling, batch chunking, custom retry logic, watermark state tracking, and detailed file logging.
* **Load Strategy:**
  * **Full Refresh (`TRUNCATE` + load / upsert):** Small, slowly changing lookup tables (`categories`, `products`, `customers`, `addresses`).
  * **Incremental Watermark Load (`WHERE updated_at > last_updated_at`):** High-volume and frequently updated tables (`orders`, `order_items`, `payments`), with chunked reads (`chunksize=5000`) on `order_items` to protect memory.
  * **Idempotency:** Loads use `INSERT ... ON CONFLICT DO UPDATE` so re-running the pipeline never creates duplicate records.
* **Failure Handling & Recovery:**
  * Database connection helpers in `src/db.py` implement automatic retries (3 attempts with wait intervals) and context managers so pooled connections always close cleanly.
  * If a run fails mid-batch (e.g., invalid credentials or network drop), the error and traceback are recorded in `logs/`, and the watermark only advances after a table loads successfully. Re-running `python src/main.py` resumes safely from the last committed watermark without duplicating rows.

---

## Warehouse Data Model (Star Schema)

See [`docs/warehouse_erd.md`](docs/warehouse_erd.md) for full grain and modeling notes.

```mermaid
erDiagram
    FACT_ORDER_ITEMS ||--o{ DIM_CUSTOMER : "belongs to"
    FACT_ORDER_ITEMS ||--o{ DIM_PRODUCT : "contains"
    FACT_ORDER_ITEMS ||--o{ DIM_DATE : "ordered on"

    FACT_ORDER_ITEMS {
        text order_item_sk PK
        bigint order_item_id UK
        bigint order_id
        text customer_sk FK
        text product_sk FK
        int order_date_sk FK
        int quantity
        numeric unit_price
        numeric cost_price
        numeric discount_pct
        numeric gross_amount
        numeric net_revenue
        numeric profit_amount
        text order_status
        text payment_method
        text payment_status
        timestamptz created_at
        timestamptz updated_at
    }

    DIM_CUSTOMER {
        text customer_sk PK
        bigint customer_id
        text first_name
        text last_name
        text full_name
        text email
        text phone
        date signup_date
        text city
        text state
        text country
        text postal_code
        boolean is_active
        timestamptz valid_from
        timestamptz valid_to
        boolean is_current
    }

    DIM_PRODUCT {
        text product_sk PK
        bigint product_id
        text sku
        text product_name
        int category_id
        text category_name
        text category_description
        numeric unit_price
        numeric cost_price
        boolean is_active
        timestamptz valid_from
        timestamptz valid_to
        boolean is_current
    }

    DIM_DATE {
        int date_sk PK
        date full_date UK
        int year
        int quarter
        int month
        text month_name
        int week_of_year
        int day_of_week
        text day_name
        boolean is_weekend
    }
```

* **Fact Table Grain:** One row per order line item (`order_item_id`) in `fact_order_items`.
* **Data Quality:** Source anomalies and cleaning rules are documented in [`docs/data_quality.md`](docs/data_quality.md).

---

## dbt Lineage Graph

![dbt Lineage Graph](docs/lineage_graph.png)

---

## Project Structure

```text
retail-data-platform/
├── README.md
├── .env.example
├── .gitignore
├── requirements.txt
├── docs/
│   ├── data_quality.md
│   ├── lineage_graph.png
│   └── warehouse_erd.md
├── sql/
│   ├── analysis_queries.sql
│   └── warehouse_ddl.sql
├── src/
│   ├── config.py
│   ├── db.py
│   ├── extract.py
│   ├── load.py
│   ├── logger.py
│   └── main.py
├── dbt_project/
│   ├── dbt_project.yml
│   ├── models/
│   │   ├── staging/
│   │   └── marts/
│   ├── seeds/
│   └── tests/
├── powerbi_dashboard/
│   ├── retail_Data_Dashboard.pbix
│   └── image/
│       └── retail_data_dashboardscrenshot.png
├── logs/
└── tests/
    └── test_conn.py
```

---

## Setup & How to Run (From a Fresh Clone)

### 1. Clone & Create Virtual Environment
```bash
git clone https://github.com
cd retail-data-platform
python -m venv .venv
# Windows:
.venv\Scripts\activate
# macOS/Linux:
source .venv/bin/activate
pip install -r requirements.txt
```

### 2. Configure Environment Variables
```bash
cp .env.example .env
# Fill in SOURCE_DB_* (Supabase session pooler) and WAREHOUSE_DB_* credentials
```

### 3. Initialize Warehouse Tables & Run Python Ingestion
```bash
psql -h localhost -p 5432 -U postgres -d retail_dw -f sql/warehouse_ddl.sql
python src/main.py
```

### 4. Run dbt Seeds, Models & Tests
```bash
cd dbt_project
dbt seed
dbt run
dbt test
```

### 5. Run Business Analysis Queries
Execute [`sql/analysis_queries.sql`](sql/analysis_queries.sql) against your `analytics` schema to answer the 5 core business questions.

### 6. Explore the BI Dashboard
Open [`powerbi_dashboard/retail_Data_Dashboard.pbix`](powerbi_dashboard/retail_Data_Dashboard.pbix) in Power BI Desktop or view the live published report below.

---

## 📊 Retail Data Dashboard (Power BI)

Explore the live interactive report here: **[View Live Power BI Dashboard](https://app.powerbi.com/view?r=eyJrIjoiZDJjZGNkMTgtM2JlYy00ZTU3LTg0MjEtNmJmMjhhMTFiYTI1IiwidCI6ImJjN2Y1MzUzLTgxZTYtNDk5My1hZjI4LTBhZGUzNWI4NzU4ZCJ9)**

### Dashboard Preview
![Retail Data Dashboard](powerbi_dashboard/image/retail_data_dashboardscrenshot.png)
