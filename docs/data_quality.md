# Data Quality Report

During initial source profiling and dbt staging transformation on the `shop` PostgreSQL schema, several data quality issues were identified and resolved before loading into the `analytics` star schema.

| Source Table | Issue Identified | Business / Pipeline Impact | Resolution Implemented |
| :--- | :--- | :--- | :--- |
| **All Source Tables** | Duplicate primary key records | Retries and updates produced multiple rows per entity ID, risking inflated revenue and row fan-out. | Deduplicated all tables in `stg_*` models using `ROW_NUMBER() OVER (PARTITION BY <id> ORDER BY updated_at DESC) = 1`. |
| **`orders`** | Inconsistent `status` values (`complete` vs. `completed`, mixed casing) | Caused `accepted_values` test failures and fragmented order status reporting. | Standardized casing with `LOWER(TRIM(status))` and normalized `'complete'` to `'completed'` in `stg_orders.sql`. |
| **`orders` / `order_items` / `products`** | Negative monetary amounts and prices | Entry errors or unadjusted values skewed revenue and profit calculations. | Applied `ABS(...)` and cast explicitly to `NUMERIC(12, 2)`. |
| **`orders` / `order_items` / `products`** | Missing (`NULL`) primary keys and numeric attributes | Null keys break referential integrity; null `cost_price` or `discount_pct` cause `NULL` arithmetic results. | Filtered `WHERE <id> IS NOT NULL` and applied `COALESCE(..., 0)` for numeric defaults. |
| **`payments`** | Multiple payment attempts per order | Joining raw payments directly to line items caused row multiplication when orders had failed retries. | Ranked payment attempts per `order_id` (`ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY paid_at DESC NULLS LAST, updated_at DESC) = 1`) in `fact_order_items.sql`. |
| **`customers` / `addresses`** | Whitespace and inconsistent text capitalization | Unstandardized emails, names, and locations broke grouping and lookups. | Normalized text fields using `TRIM()`, `LOWER()`, and `INITCAP()`. |