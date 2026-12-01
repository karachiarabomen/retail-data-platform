{{ config(materialized='table') }}

with customers as (
    select * from {{ ref('stg_customers') }}
),

addresses as (
    select
        *,
        row_number() over (
            partition by customer_id
            order by is_default desc, updated_at desc
        ) as addr_rank
    from {{ ref('stg_addresses') }}
),

primary_address as (
    select * from addresses
    where addr_rank = 1
),

region_map as (
    select distinct on (upper(trim(state)))
        state,
        geopolitical_zone,
        country
    from {{ ref('state_region_mapping') }}
)

select distinct on (c.customer_id)
    md5(cast(c.customer_id as text)) as customer_sk,
    c.customer_id,
    c.first_name,
    c.last_name,
    c.first_name || ' ' || c.last_name as full_name,
    c.email,
    c.phone,
    date(c.created_at) as signup_date,
    a.city,
    initcap(a.state) as state,
    coalesce(r.geopolitical_zone, 'Unknown') as geopolitical_zone,
    coalesce(r.country, initcap(a.country), 'Nigeria') as country,
    a.postal_code,
    true as is_active,
    c.created_at as valid_from,
    cast(null as timestamptz) as valid_to,
    true as is_current
from customers c
left join primary_address a
    on c.customer_id = a.customer_id
left join region_map r
    on upper(trim(a.state)) = upper(trim(r.state))
order by c.customer_id, c.updated_at desc