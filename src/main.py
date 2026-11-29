from datetime import datetime
from src.config import FULL_LOAD_TABLES, INCREMENTAL_TABLES, CHUNK_SIZE
from src.db import get_source_engine, get_warehouse_engine
from src.extract import (
    extract_full_table,
    extract_incremental_chunks,
    get_last_watermark,
)
from src.load import upsert_dataframe, update_watermark
from src.logger import get_logger

logger = get_logger()


def run_pipeline() -> None:
    start_time = datetime.now()
    logger.info("=== Starting Retail ETL Pipeline ===")

    try:
        source_engine = get_source_engine()
        warehouse_engine = get_warehouse_engine()

        # 1. Full load tables
        for table_name, pk_col in FULL_LOAD_TABLES.items():
            df = extract_full_table(source_engine, table_name)
            loaded = upsert_dataframe(warehouse_engine, df, table_name, pk_col)
            logger.info(f"Loaded {loaded} rows into staging.{table_name}")

        # 2. Incremental load tables (using updated_at watermark + chunking)
        for table_name, pk_col in INCREMENTAL_TABLES.items():
            watermark = get_last_watermark(warehouse_engine, table_name)
            total_read = 0
            total_loaded = 0
            max_updated_at = None

            for chunk_df in extract_incremental_chunks(source_engine, table_name, watermark, CHUNK_SIZE):
                chunk_len = len(chunk_df)
                total_read += chunk_len
                loaded = upsert_dataframe(warehouse_engine, chunk_df, table_name, pk_col)
                total_loaded += loaded

                if "updated_at" in chunk_df.columns and not chunk_df["updated_at"].dropna().empty:
                    chunk_max = chunk_df["updated_at"].max()
                    if max_updated_at is None or chunk_max > max_updated_at:
                        max_updated_at = chunk_max

            logger.info(
                f"Finished staging.{table_name}: rows_read={total_read}, rows_loaded={total_loaded}"
            )
            if total_loaded > 0 and max_updated_at is not None:
                update_watermark(warehouse_engine, table_name, max_updated_at, total_loaded)

        duration = (datetime.now() - start_time).total_seconds()
        logger.info(f"=== Pipeline completed successfully in {duration:.2f}s ===")

    except Exception as e:
        logger.exception(f"Pipeline failed with error: {e}")
        raise


if __name__ == "__main__":
    run_pipeline()