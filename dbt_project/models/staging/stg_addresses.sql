with source as (
    select * from {{ source('retail_staging', 'addresses') }}
    where address_id is not null
),

deduplicated as (
    select
        *,
        row_number() over (
            partition by address_id
            order by updated_at desc
        ) as row_num
    from source
)

select
    address_id,
    customer_id,
    lower(trim(address_type)) as address_type,
    initcap(trim(address_line)) as address_line,
    initcap(trim(city)) as city,
    upper(trim(state)) as state,
    upper(trim(country)) as country,
    trim(postal_code) as postal_code,
    coalesce(is_default, false) as is_default,
    created_at,
    updated_at
from deduplicated
where row_num = 1