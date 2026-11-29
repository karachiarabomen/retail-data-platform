import os
from dotenv import load_dotenv

load_dotenv()

SOURCE_DB_URL = (
    f"postgresql+psycopg2://{os.getenv('SOURCE_DB_USER')}:{os.getenv('SOURCE_DB_PASSWORD')}"
    f"@{os.getenv('SOURCE_DB_HOST')}:{os.getenv('SOURCE_DB_PORT')}/{os.getenv('SOURCE_DB_NAME')}"
)

WAREHOUSE_DB_URL = (
    f"postgresql+psycopg2://{os.getenv('WAREHOUSE_DB_USER')}:{os.getenv('WAREHOUSE_DB_PASSWORD')}"
    f"@{os.getenv('WAREHOUSE_DB_HOST')}:{os.getenv('WAREHOUSE_DB_PORT')}/{os.getenv('WAREHOUSE_DB_NAME')}"
)

FULL_LOAD_TABLES = {
    "categories": "category_id",
    "customers": "customer_id",
    "addresses": "address_id",
    "products": "product_id",
}

INCREMENTAL_TABLES = {
    "orders": "order_id",
    "order_items": "order_item_id",
    "payments": "payment_id",
}

CHUNK_SIZE = 1000