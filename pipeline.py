import os
import pandas as pd

RAW_FILE = "orders_raw.csv"  # Single-line raw file config
STORES_FILE = "dark_stores.csv"
SLA_MINUTES = 10.0

CITY_MAP = {
    "bangalore": "Bengaluru",
    "bengaluru": "Bengaluru",
    "mumbai": "Mumbai",
    "test": "test",
}


def clean(raw: pd.DataFrame, stores: pd.DataFrame | None = None) -> pd.DataFrame:
    """Clean raw orders data, drop test rows, and enrich city/cluster from stores."""
    df = raw.copy()

    if "order_id" in df.columns:
        df = df.drop_duplicates(subset=["order_id"], keep="first").copy()

    df["order_ts"] = pd.to_datetime(df["order_ts"], errors="coerce")
    df["status"] = df["status"].astype(str).str.strip().str.lower()

    if "city" in df.columns:
        raw_city = df["city"].astype(str).str.strip()
        df["city"] = raw_city.str.lower().map(CITY_MAP).fillna(raw_city.str.title())

    if stores is not None and not stores.empty and "store_id" in df.columns:
        s_df = stores.copy()
        rename_map = {}
        if "dark_store_id" in s_df.columns and "store_id" not in s_df.columns:
            rename_map["dark_store_id"] = "store_id"
        if "store_cluster" in s_df.columns and "cluster" not in s_df.columns:
            rename_map["store_cluster"] = "cluster"
        if rename_map:
            s_df = s_df.rename(columns=rename_map)

        if "store_id" in s_df.columns:
            store_cols = [c for c in ["store_id", "city", "cluster"] if c in s_df.columns]
            s_clean = s_df[store_cols].drop_duplicates(subset=["store_id"]).copy()
            df = df.merge(s_clean, on="store_id", how="left", suffixes=("", "_store"))
            for col in ("city", "cluster"):
                store_col = f"{col}_store"
                if store_col in df.columns:
                    df[col] = df[col].fillna(df[store_col]) if col in df.columns else df[store_col]
                    df = df.drop(columns=[store_col])

    if "city" in df.columns:
        df = df[df["city"].astype(str).str.strip().str.lower() != "test"].copy()

    for col in ("items", "order_value_inr", "distance_km", "delivery_minutes"):
        if col in df.columns:
            df[col] = pd.to_numeric(df[col], errors="coerce")

    valid_mask = df["delivery_minutes"].isna() | (df["delivery_minutes"] > 0)
    df = df[valid_mask].copy()

    df["is_delivered"] = df["status"] == "delivered"
    df["on_time_10m"] = (
        df["is_delivered"]
        & df["delivery_minutes"].notna()
        & (df["delivery_minutes"] <= SLA_MINUTES)
    )
    iso_week = df["order_ts"].dt.isocalendar().week
    df["week_no"] = iso_week - iso_week.min() + 1
    df["hour"] = df["order_ts"].dt.hour

    return df


def check(raw: pd.DataFrame, clean_df: pd.DataFrame) -> None:
    """Print reconciliation between raw and cleaned orders."""
    raw_rows = len(raw)
    clean_rows = len(clean_df)
    raw_status = raw["status"].astype(str).str.strip().str.lower()
    raw_delivered = int((raw_status == "delivered").sum())
    raw_cancelled = int((raw_status == "cancelled").sum())
    clean_delivered = int((clean_df["status"] == "delivered").sum())
    clean_cancelled = int((clean_df["status"] == "cancelled").sum())
    delivered_with_mins = int(
        clean_df.loc[clean_df["status"] == "delivered", "delivery_minutes"].notna().sum()
    )

    print("=== A1 RECONCILIATION ===")
    print(f"Raw rows: {raw_rows} | Clean rows: {clean_rows} | Diff: {clean_rows - raw_rows}")
    print(f"Raw status: delivered={raw_delivered}, cancelled={raw_cancelled}")
    print(f"Clean status: delivered={clean_delivered}, cancelled={clean_cancelled}")
    print(f"Delivered with non-null delivery_minutes: {delivered_with_mins}")


def summarize(clean_df: pd.DataFrame) -> None:
    """Print overall compliance, compliance by city, and the worst cluster."""
    deliv = clean_df[
        (clean_df["status"] == "delivered") & (clean_df["delivery_minutes"].notna())
    ].copy()
    overall_on_time = int((deliv["delivery_minutes"] <= SLA_MINUTES).sum())
    overall_total = len(deliv)
    overall_pct = (overall_on_time / overall_total * 100) if overall_total else 0.0

    print("\n=== A3 COMPLIANCE SUMMARY ===")
    print(f"Overall SLA (<= {SLA_MINUTES:.0f}m): {overall_pct:.2f}% ({overall_on_time}/{overall_total})")

    print("By city:")
    for city, g in deliv.groupby("city", sort=True):
        c_on_time = int((g["delivery_minutes"] <= SLA_MINUTES).sum())
        c_total = len(g)
        c_pct = (c_on_time / c_total * 100) if c_total else 0.0
        print(f"  {city}: {c_pct:.2f}% ({c_on_time}/{c_total})")

    if "cluster" in deliv.columns and deliv["cluster"].notna().any():
        cluster_pct = (
            deliv.dropna(subset=["cluster"])
            .groupby("cluster")["delivery_minutes"]
            .apply(lambda s: (s <= SLA_MINUTES).mean() * 100)
            .sort_values(ascending=True)
        )
        worst_cluster = cluster_pct.index[0]
        worst_pct = cluster_pct.iloc[0]
        print(f"Worst cluster: {worst_cluster} ({worst_pct:.2f}%)")
    else:
        print("Worst cluster: N/A ('cluster' column missing or empty after clean)")


def main() -> None:
    source_path = RAW_FILE if os.path.exists(RAW_FILE) else "orders_clean.csv"
    stores_path = (
        STORES_FILE
        if os.path.exists(STORES_FILE)
        else ("stores.csv" if os.path.exists("stores.csv") else None)
    )

    raw = pd.read_csv(source_path)
    stores = pd.read_csv(stores_path) if stores_path else None

    cleaned = clean(raw, stores)
    check(raw, cleaned)
    summarize(cleaned)


if __name__ == "__main__":
    main()
