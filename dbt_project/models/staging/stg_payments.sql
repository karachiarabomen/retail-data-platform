with source as (
    select * from {{ source('retail_staging', 'payments') }}
    where payment_id is not null
),

deduplicated as (
    select
        *,
        row_number() over (
            partition by payment_id
            order by updated_at desc
        ) as row_num
    from source
)

select
    payment_id,
    order_id,
    lower(trim(payment_method)) as payment_method,
    lower(trim(payment_status)) as payment_status,
    abs(amount)::numeric(12, 2) as amount,
    trim(transaction_ref) as transaction_ref,
    paid_at,
    created_at,
    updated_at
from deduplicated
where row_num = 1