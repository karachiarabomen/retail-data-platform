import time
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine
from src.config import SOURCE_DB_URL, WAREHOUSE_DB_URL
from src.logger import get_logger

logger = get_logger()


def get_engine_with_retry(db_url: str, label: str, max_retries: int = 3, delay_sec: int = 3) -> Engine:
    for attempt in range(1, max_retries + 1):
        try:
            engine = create_engine(db_url, pool_pre_ping=True)
            with engine.connect() as conn:
                conn.execute(text("SELECT 1"))
            logger.info(f"Connected to {label} database (attempt {attempt}/{max_retries})")
            return engine
        except Exception as e:
            logger.warning(f"Connection to {label} failed on attempt {attempt}/{max_retries}: {e}")
            if attempt == max_retries:
                logger.error(f"All {max_retries} connection attempts to {label} failed.")
                raise
            time.sleep(delay_sec)


def get_source_engine() -> Engine:
    return get_engine_with_retry(SOURCE_DB_URL, "source (Supabase)")


def get_warehouse_engine() -> Engine:
    return get_engine_with_retry(WAREHOUSE_DB_URL, "warehouse (retail_dw)")