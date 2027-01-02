"""Reproduce Blinkit A3 baseline SLA compliance in SQLite and pandas."""

from pathlib import Path
import sqlite3
import pandas as pd


def load_sqlite(db_path: Path, csv_path: Path) -> sqlite3.Connection:
    """Load orders_clean.csv into SQLite and return the connection."""
    con = sqlite3.connect(db_path)
    orders_clean = pd.read_csv(csv_path)
    orders_clean.to_sql("orders_clean", con, if_exists="replace", index=False)
    return con


def run_sql_file(con: sqlite3.Connection, sql_path: Path) -> pd.DataFrame:
    """Execute a SQL file against SQLite and return the result DataFrame."""
    query = sql_path.read_text(encoding="utf-8")
    return pd.read_sql_query(query, con)


def pandas_baseline(orders_clean: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Compute overall and by-city SLA compliance (<= 10 min) in pandas."""
    delivered = orders_clean[
        (orders_clean["status"] == "delivered") & (orders_clean["delivery_minutes"].notna())
    ].copy()
    delivered["delivery_minutes"] = pd.to_numeric(delivered["delivery_minutes"], errors="coerce")
    delivered["on_time"] = delivered["delivery_minutes"] <= 10

    overall_df = pd.DataFrame(
        [
            {
                "delivered_orders": int(len(delivered)),
                "on_time_orders": int(delivered["on_time"].sum()),
                "compliance_pct": round(float(delivered["on_time"].mean() * 100), 2),
            }
        ]
    )

    by_city_df = (
        delivered.groupby("city", as_index=False)
        .agg(
            delivered_orders=("order_id", "count"),
            on_time_orders=("on_time", "sum"),
        )
        .sort_values("city")
    )
    by_city_df["on_time_orders"] = by_city_df["on_time_orders"].astype(int)
    by_city_df["compliance_pct"] = (
        by_city_df["on_time_orders"] / by_city_df["delivered_orders"] * 100
    ).round(2)
    return overall_df, by_city_df


def main() -> None:
    """Run A3 SQL and pandas baseline checks and verify agreement."""
    base_dir = Path(".")
    csv_path = base_dir / "orders_clean.csv"
    db_path = base_dir / "qc.db"

    orders_clean = pd.read_csv(csv_path)
    con = load_sqlite(db_path, csv_path)
    try:
        sql_overall = run_sql_file(con, base_dir / "sql" / "a3_overall.sql")
        sql_city = run_sql_file(con, base_dir / "sql" / "a3_by_city.sql")
        sql_week = run_sql_file(con, base_dir / "sql" / "a3_by_week.sql")
    finally:
        con.close()

    py_overall, py_city = pandas_baseline(orders_clean)

    print("A3 SQL Overall")
    print(sql_overall.to_string(index=False))
    print("\nA3 pandas Overall")
    print(py_overall.to_string(index=False))

    print("\nA3 SQL By City")
    print(sql_city.to_string(index=False))
    print("\nA3 pandas By City")
    print(py_city.to_string(index=False))

    print("\nA3 SQL By Week (1..4)")
    print(sql_week.to_string(index=False))

    overall_diff = (sql_overall["compliance_pct"] - py_overall["compliance_pct"]).abs().max()
    city_merged = sql_city.merge(py_city, on="city", suffixes=("_sql", "_py"))
    city_diff = (city_merged["compliance_pct_sql"] - city_merged["compliance_pct_py"]).abs().max()
    print(f"\nMax abs diff overall: {overall_diff:.4f} pp | by city: {city_diff:.4f} pp")


if __name__ == "__main__":
    main()
