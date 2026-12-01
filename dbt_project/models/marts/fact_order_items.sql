{{
    config(
        materialized='incremental',
        unique_key='order_item_sk'
    )
}}

with order_items as (
    select * from {{ ref('stg_order_items') }}
    {% if is_incremental() %}
    where updated_at > (select coalesce(max(updated_at), '1900-01-01'::timestamptz) from {{ this }})
    {% endif %}
),

orders as (
    select * from {{ ref('stg_orders') }}
),

products as (
    select * from {{ ref('stg_products') }}
),

payments as (
    select
        *,
        row_number() over (
            partition by order_id
            order by paid_at desc nulls last, updated_at desc
        ) as pay_rank
    from {{ ref('stg_payments') }}
),

latest_payment as (
    select * from payments
    where pay_rank = 1
),

calculated as (
    select
        md5(cast(oi.order_item_id as text)) as order_item_sk,
        oi.order_item_id,
        oi.order_id,
        md5(cast(o.customer_id as text)) as customer_sk,
        md5(cast(oi.product_id as text)) as product_sk,
        to_char(date(o.order_date), 'YYYYMMDD')::integer as order_date_sk,
        oi.quantity,
        oi.unit_price,
        coalesce(p.cost_price, 0)::numeric(10, 2) as cost_price,
        oi.discount_pct,
        round((oi.quantity * oi.unit_price)::numeric, 2) as gross_amount,
        round((oi.quantity * oi.unit_price * (1 - (oi.discount_pct / 100.0)))::numeric, 2) as net_revenue,
        o.order_status,
        lp.payment_method,
        lp.payment_status,
        oi.created_at,
        oi.updated_at
    from order_items oi
    inner join orders o
        on oi.order_id = o.order_id
    left join products p
        on oi.product_id = p.product_id
    left join latest_payment lp
        on o.order_id = lp.order_id
)

select
    order_item_sk,
    order_item_id,
    order_id,
    customer_sk,
    product_sk,
    order_date_sk,
    quantity,
    unit_price,
    cost_price,
    discount_pct,
    gross_amount,
    net_revenue,
    round((net_revenue - (quantity * cost_price))::numeric, 2) as profit_amount,
    order_status,
    payment_method,
    payment_status,
    created_at,
    updated_at
from calculated