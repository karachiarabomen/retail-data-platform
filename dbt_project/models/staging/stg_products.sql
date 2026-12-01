with source as (
    select * from {{ source('retail_staging', 'products') }}
    where product_id is not null
),

deduplicated as (
    select
        *,
        row_number() over (
            partition by product_id
            order by updated_at desc
        ) as row_num
    from source
)

select
    product_id,
    category_id,
    upper(trim(sku)) as sku,
    initcap(trim(product_name)) as product_name,
    abs(unit_price)::numeric(10, 2) as unit_price,
    abs(cost_price)::numeric(10, 2) as cost_price,
    coalesce(is_active, true) as is_active,
    created_at,
    updated_at
from deduplicated
where row_num = 1
  and unit_price is not null
  and unit_price <> 0