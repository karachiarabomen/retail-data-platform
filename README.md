# Online Retail Data Platform (ELT Pipeline)

An end-to-end data engineering platform that extracts transactional e-commerce data from a read-only PostgreSQL source (`shop` schema on Supabase), loads it incrementally into a PostgreSQL data warehouse (`retail_staging`), transforms it into an analytics-ready star schema (`analytics`) using **dbt**, and visualizes business KPIs in **Power BI**.

## Project Skills Demonstrated

- Python-based data extraction and loading
- Full and incremental data loading
- PostgreSQL database management
- SQL development and business analysis
- Batch processing and chunked data extraction
- UPSERT operations and idempotent data loading
- Watermark-based data extraction
- Transaction handling and data integrity
- Retry mechanisms and error handling
- Pipeline logging and execution monitoring
- dbt data transformation and modelling
- Data cleaning and deduplication
- Dimensional modelling and star schema design
- Data quality validation and testing
- Data reconciliation and profiling
- Power BI dashboard development and interactive reporting
- Git and GitHub version control
- Technical documentation and project reporting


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

- **Why Python:** Selected over managed sync tools for direct programmatic control over connection pooling (psycopg2), environment configuration (python-dotenv), batch chunking, incremental watermarks, UPSERT operations, retry handling, and execution logging.
- Load Strategy:
  - Full Refresh (TRUNCATE + load / upsert): Small, slowly changing lookup tables (categories, products, customers, addresses).
  - Incremental Watermark Load (WHERE updated_at > last_updated_at): High-volume and frequently updated tables (orders, order_items, payments), using chunked reads (maximum chunk size of 500) on order_items to protect memory.
- Idempotency: Loads use INSERT ... ON CONFLICT DO UPDATE so re-running the pipeline never creates duplicate records.
- Failure Handling & Recovery:
  - Database connection helpers in src/db.py implement automatic retries (3 attempts with wait intervals) and context managers so pooled connections always close cleanly.
  - Pipeline run history and simulated or runtime errors (with tracebacks) are recorded in logs/ and warehouse metadata. If a run fails mid-batch, the watermark remains unchanged and advances only after a table loads successfully—allowing python src/main.py to resume safely without duplicating rows.

## Pipeline Validation & Reliability Testing
The ingestion layer was validated against core pagination, idempotency, and failure-recovery scenarios:
Test Scenario
Validation Outcome
Pagination
Extracted 3,651 order_items across 8 chunks (maximum chunk size of 500).
Idempotency
Repeatedly loaded 27 order_items without duplicating records or increasing row counts.
Pipeline Run History
Recorded execution metadata for both successful and failed pipeline runs.
Failure Logging
Simulated an extraction failure and verified the error and message were captured in logs.
Recovery Rerun
Confirmed a clean, successful pipeline execution immediately following a failed run.
Partial-Chunk Recovery
Verified in an isolated test that committed records survive a mid-batch failure and UPSERT prevents duplicates on retry.
Watermark Protection
Verified in an isolated test that the watermark stays unchanged after a failure and advances only after a successful retry.

## Testing Qualification: 
The partial-chunk recovery and watermark protection tests were executed against a dedicated test schema. These results validate the underlying transaction and UPSERT recovery pattern rather than a simulated failure inside the full production pipeline. 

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

The full dbt test execution completed successfully.

## dbt Data Quality Testing

The dbt transformation layer was validated using automated data quality tests to ensure the reliability, consistency, and integrity of the analytical models.

## Test Execution Results

Metric| Result
Total Tests Executed| 19
Tests Passed| 19
Tests Failed| 0
Success Rate| 100%

**Result:** All 19 dbt tests executed successfully, confirming that the tested data models satisfied their defined data quality constraints.

## Data Quality Assessment and Resolutions

During source data profiling and dbt staging transformations on the "shop" PostgreSQL schema, several data quality issues were identified and addressed before loading the cleaned data into the "analytics" star schema.

Source Table| Issue Identified| Business / Pipeline Impact| Resolution Implemented
All Source Tables| Duplicate primary key records| Risk of duplicate entities, inflated revenue and row multiplication.| Applied "ROW_NUMBER()" deduplication in staging models, retaining the latest record per entity ID.
"orders"| Inconsistent status values and mixed casing| Fragmented order status reporting and inconsistent test results.| Standardized values using "LOWER(TRIM(status))" and normalized "complete" to "completed".
"orders", "order_items", "products"| Negative monetary amounts and prices| Potential distortion of revenue and profit calculations.| Investigated and corrected invalid negative values, with explicit "NUMERIC(12,2)" casting.
"orders", "order_items", "products"| Missing primary keys and numeric attributes| Potential referential integrity issues and incomplete calculations.| Excluded records with missing primary keys and applied appropriate numeric defaults where justified.
"payments"| Multiple payment attempts per order| Potential row multiplication and inaccurate payment aggregation when joining with order items.| Ranked payment attempts using "ROW_NUMBER()" to identify the appropriate payment record according to the transformation logic.
"customers", "addresses"| Whitespace and inconsistent text capitalization| Inconsistent customer grouping, matching and location reporting.| Standardized text fields using "TRIM()", "LOWER()" and "INITCAP()".

Data Quality Outcome

The identified issues were addressed through SQL-based staging transformations and validated using automated dbt tests.

The result is a more consistent analytical dataset, supporting reliable dimensional modelling and downstream business intelligence reporting.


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
git clone https://github.com/karachiarabomen/retail-data-platform.git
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
