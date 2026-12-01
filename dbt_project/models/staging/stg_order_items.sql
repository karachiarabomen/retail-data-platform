with source as (
    select * from {{ source('retail_staging', 'order_items') }}
    where order_item_id is not null
),

deduplicated as (
    select
        *,
        row_number() over (
            partition by order_item_id
            order by updated_at desc
        ) as row_num
    from source
)

select
    order_item_id,
    order_id,
    product_id,
    abs(quantity)::integer as quantity,
    abs(unit_price)::numeric(10, 2) as unit_price,
    coalesce(greatest(discount_pct, 0), 0)::numeric(5, 2) as discount_pct,
    created_at,
    updated_at
from deduplicated
where row_num = 1
  and quantity is not null
  and quantity <> 0