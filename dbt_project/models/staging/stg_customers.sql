with source as (
    select * from {{ source('retail_staging', 'customers') }}
    where customer_id is not null
),

deduplicated as (
    select
        *,
        row_number() over (
            partition by customer_id
            order by updated_at desc
        ) as row_num
    from source
)

select
    customer_id,
    initcap(trim(first_name)) as first_name,
    initcap(trim(last_name)) as last_name,
    lower(trim(email)) as email,
    nullif(trim(phone), '') as phone,
    created_at,
    updated_at
from deduplicated
where row_num = 1