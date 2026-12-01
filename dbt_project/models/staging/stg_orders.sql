with source as (
    select * from {{ source('retail_staging', 'orders') }}
    where order_id is not null
),

deduplicated as (
    select
        *,
        row_number() over (
            partition by order_id
            order by updated_at desc
        ) as row_num
    from source
)

select
    order_id,
    customer_id,
    shipping_address_id,
    order_date,
    case
        when lower(trim(status)) = 'complete' then 'completed'
        else lower(trim(status))
    end as order_status,
    abs(total_amount)::numeric(12, 2) as total_amount,
    created_at,
    updated_at
from deduplicated
where row_num = 1