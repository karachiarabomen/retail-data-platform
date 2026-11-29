from typing import Iterator, Optional
import pandas as pd
from sqlalchemy import text
from sqlalchemy.engine import Engine
from src.config import CHUNK_SIZE
from src.logger import get_logger

logger = get_logger()


def get_last_watermark(warehouse_engine: Engine, table_name: str) -> Optional[str]:
    query = text("SELECT last_updated_at FROM staging.etl_watermarks WHERE table_name = :table_name")
    with warehouse_engine.connect() as conn:
        result = conn.execute(query, {"table_name": table_name}).fetchone()
    return result[0].isoformat() if result and result[0] else None


def extract_full_table(source_engine: Engine, table_name: str) -> pd.DataFrame:
    logger.info(f"Extracting full table: shop.{table_name}")
    query = f"SELECT * FROM shop.{table_name}"
    df = pd.read_sql(query, source_engine)
    logger.info(f"Read {len(df)} rows from shop.{table_name}")
    return df


def extract_incremental_chunks(
    source_engine: Engine,
    table_name: str,
    watermark: Optional[str],
    chunksize: int = CHUNK_SIZE,
) -> Iterator[pd.DataFrame]:
    if watermark:
        logger.info(f"Extracting incremental rows from shop.{table_name} where updated_at > '{watermark}'")
        query = text(f"SELECT * FROM shop.{table_name} WHERE updated_at > :watermark ORDER BY updated_at ASC")
        params = {"watermark": watermark}
    else:
        logger.info(f"No watermark found for {table_name}; performing initial full load in chunks of {chunksize}")
        query = text(f"SELECT * FROM shop.{table_name} ORDER BY updated_at ASC")
        params = {}

    with source_engine.connect() as conn:
        for chunk_df in pd.read_sql(query, conn, params=params, chunksize=chunksize):
            yield chunk_df