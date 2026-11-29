import pandas as pd
from sqlalchemy import text, MetaData, Table
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.engine import Engine
from src.logger import get_logger

logger = get_logger()


def upsert_dataframe(warehouse_engine: Engine, df: pd.DataFrame, table_name: str, pk_column: str) -> int:
    if df.empty:
        return 0

    df = df.copy()
    if "updated_at" in df.columns:
        df = df.sort_values("updated_at").drop_duplicates(subset=[pk_column], keep="last")
    else:
        df = df.drop_duplicates(subset=[pk_column], keep="last")

    df["_loaded_at"] = pd.Timestamp.utcnow()
    # Convert to object dtype first so pandas NaT becomes Python None instead of 'NaT'
    records = df.astype(object).where(pd.notnull(df), None).to_dict(orient="records")

    metadata = MetaData(schema="staging")
    target_table = Table(table_name, metadata, autoload_with=warehouse_engine)

    stmt = insert(target_table).values(records)
    update_cols = {
        col.name: stmt.excluded[col.name]
        for col in target_table.columns
        if col.name != pk_column
    }
    upsert_stmt = stmt.on_conflict_do_update(
        index_elements=[pk_column],
        set_=update_cols,
    )

    with warehouse_engine.begin() as conn:
        conn.execute(upsert_stmt)

    return len(records)


def update_watermark(warehouse_engine: Engine, table_name: str, max_updated_at, rows_loaded: int) -> None:
    if max_updated_at is None:
        return

    query = text("""
        INSERT INTO staging.etl_watermarks (table_name, last_updated_at, rows_loaded, last_run_at)
        VALUES (:table_name, :last_updated_at, :rows_loaded, NOW())
        ON CONFLICT (table_name) DO UPDATE SET
            last_updated_at = EXCLUDED.last_updated_at,
            rows_loaded = EXCLUDED.rows_loaded,
            last_run_at = NOW();
    """)
    with warehouse_engine.begin() as conn:
        conn.execute(
            query,
            {
                "table_name": table_name,
                "last_updated_at": max_updated_at,
                "rows_loaded": rows_loaded,
            },
        )
    logger.info(f"Updated watermark for {table_name} -> {max_updated_at}")