with products as (
    select * from {{ ref('stg_products') }}
),

categories as (
    select * from {{ ref('stg_categories') }}
)

select
    md5(cast(p.product_id as text)) as product_sk,
    p.product_id,
    p.sku,
    p.product_name,
    p.category_id,
    coalesce(c.category_name, 'Uncategorized') as category_name,
    c.category_description,
    p.unit_price,
    p.cost_price,
    p.is_active,
    p.created_at as valid_from,
    cast(null as timestamptz) as valid_to,
    true as is_current
from products p
left join categories c
    on p.category_id = c.category_id