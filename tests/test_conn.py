import os
import psycopg2
from dotenv import load_dotenv

load_dotenv()

try:
    conn = psycopg2.connect(
        host=os.getenv("SOURCE_DB_HOST"),
        port=os.getenv("SOURCE_DB_PORT"),
        dbname=os.getenv("SOURCE_DB_NAME"),
        user=os.getenv("SOURCE_DB_USER"),
        password=os.getenv("SOURCE_DB_PASSWORD"),
    )
    with conn.cursor() as cur:
        cur.execute("SELECT count(*) FROM shop.customers;")
        count = cur.fetchone()
        print(f"Success! shop.customers row count: {count}")
    conn.close()
except Exception as e:
    print(f"Connection failed: {e}")