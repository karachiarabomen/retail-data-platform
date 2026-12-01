SELECT
    category_id,
    INITCAP(TRIM(category_name)) AS category_name,
    COALESCE(NULLIF(TRIM(description), ''), 'No description') AS category_description,
    created_at,
    updated_at
FROM {{ source('retail_staging', 'categories') }}
WHERE category_id IS NOT NULL