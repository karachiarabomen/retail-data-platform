# Data Warehouse Star Schema

## Star Schema ERD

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

## Grain & Design Decisions

* **Grain of `fact_order_items`:** One row represents a single product line item (`order_item_id`) within a customer order (`order_id`).
* **Handling Historical Changes (SCD Type 2):** Attributes such as a customer's city (`dim_customer`) and a product's price (`dim_product`) change over time. Using surrogate keys (`customer_sk`, `product_sk`) alongside `valid_from`, `valid_to`, and `is_current` ensures historical orders remain accurately tied to the customer's location and product's catalog attributes at the time of purchase.
* **Denormalization:** `addresses` is flattened into `dim_customer` and `categories` is flattened into `dim_product` to minimize joins for downstream BI queries.
* **Payment Deduplication:** Multiple payment attempts per `order_id` are ranked using `ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY paid_at DESC NULLS LAST, updated_at DESC)` so each line item reflects the final payment status without row fan-out.
*