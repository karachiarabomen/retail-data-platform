with date_spine as (
    select distinct
        date(order_date) as date_day
    from {{ ref('stg_orders') }}
    where order_date is not null
)

select
    to_char(date_day, 'YYYYMMDD')::integer as date_sk,
    date_day as full_date,
    extract(year from date_day)::integer as year,
    extract(quarter from date_day)::integer as quarter,
    extract(month from date_day)::integer as month,
    trim(to_char(date_day, 'Month')) as month_name,
    extract(week from date_day)::integer as week_of_year,
    extract(isodow from date_day)::integer as day_of_week,
    trim(to_char(date_day, 'Day')) as day_name,
    case when extract(isodow from date_day) in (6, 7) then true else false end as is_weekend
from date_spine