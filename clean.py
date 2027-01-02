"""Clean Blinkit raw order records and reconcile against dark store metadata."""

from pathlib import Path
import pandas as pd


def load_inputs(data_dir: Path = Path(".")) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Load orders_raw.csv and dark_stores.csv from the given directory."""
    orders_raw = pd.read_csv(data_dir / "orders_raw.csv")
    dark_stores = pd.read_csv(data_dir / "dark_stores.csv")
    return orders_raw, dark_stores


def clean_orders(
    orders_raw: pd.DataFrame, dark_stores: pd.DataFrame
) -> tuple[pd.DataFrame, dict[str, int]]:
    """Apply A1 cleaning rules in order and return cleaned orders plus reconciliation counts."""
    raw_rows = len(orders_raw)

    # 1. Remove exact duplicate rows
    after_dups = orders_raw.drop_duplicates().copy()
    duplicates_removed = raw_rows - len(after_dups)

    # 2. Remove test records (customer_id == 'test_01')
    after_tests = after_dups[after_dups["customer_id"] != "test_01"].copy()
    test_records_removed = len(after_dups) - len(after_tests)

    # 3. Replace city and bring in cluster via merge on store_id
    stores_clean = dark_stores[["store_id", "city", "cluster"]].drop_duplicates(
        subset=["store_id"]
    )
    orders_clean = after_tests.drop(columns=["city"], errors="ignore").merge(
        stores_clean,
        on="store_id",
        how="left",
        validate="many_to_one",
    )

    if orders_clean["city"].isna().any() or orders_clean["cluster"].isna().any():
        missing_stores = (
            orders_clean.loc[orders_clean["cluster"].isna(), "store_id"].unique().tolist()
        )
        raise ValueError(f"Unmatched store_id values after merge: {missing_stores}")

    expected_cities = set(stores_clean["city"].unique())
    actual_cities = set(orders_clean["city"].unique())
    if not actual_cities.issubset(expected_cities):
        raise ValueError(
            f"Unexpected city values after merge: {sorted(actual_cities - expected_cities)}"
        )

    delivery_mins = pd.to_numeric(orders_clean["delivery_minutes"], errors="coerce")
    cancelled_rows = int(orders_clean["status"].eq("cancelled").sum())
    delivered_rows = int(orders_clean["status"].eq("delivered").sum())

    if cancelled_rows + delivered_rows != len(orders_clean):
        other_statuses = (
            orders_clean.loc[~orders_clean["status"].isin(["cancelled", "delivered"]), "status"]
            .value_counts()
            .to_dict()
        )
        raise ValueError(f"Unexpected order statuses found: {other_statuses}")

    if orders_clean.loc[orders_clean["status"] == "delivered", "delivery_minutes"].isna().any():
        raise ValueError("Found delivered orders with missing delivery_minutes.")

    orders_clean["delivery_minutes"] = delivery_mins

    summary = {
        "raw_rows": raw_rows,
        "duplicates_removed": duplicates_removed,
        "test_records_removed": test_records_removed,
        "clean_rows": len(orders_clean),
        "cancelled": cancelled_rows,
        "delivered": delivered_rows,
    }
    return orders_clean, summary


def print_reconciliation(summary: dict[str, int]) -> None:
    """Print the A1 reconciliation table and one-sentence skip impacts."""
    recon_df = pd.DataFrame(
        [
            {"metric": "raw_rows", "count": summary["raw_rows"]},
            {"metric": "duplicates_removed", "count": summary["duplicates_removed"]},
            {"metric": "test_records_removed", "count": summary["test_records_removed"]},
            {"metric": "clean_rows", "count": summary["clean_rows"]},
            {"metric": "cancelled", "count": summary["cancelled"]},
            {"metric": "delivered", "count": summary["delivered"]},
        ]
    )
    print("\nA1 Reconciliation Table")
    print(recon_df.to_string(index=False))

    print("\nImpact if each step were skipped:")
    print(
        "- Deduplication: Total rows and delivered order counts would be inflated by 240 exact "
        "duplicate records, skewing volume and SLA weights."
    )
    print(
        "- Test-record removal: 30 synthetic test_01 rows (including 1.0-minute deliveries) would "
        "remain in the dataset and artificially lift SLA compliance."
    )
    print(
        "- Store metadata merge: Raw city spelling/casing variants (and 'test') would fragment "
        "city groupings and leave cluster missing."
    )


def main() -> None:
    """Run A1 cleaning and write orders_clean.csv."""
    data_dir = Path(".")
    orders_raw, dark_stores = load_inputs(data_dir)
    orders_clean, summary = clean_orders(orders_raw, dark_stores)
    orders_clean.to_csv(data_dir / "orders_clean.csv", index=False)
    print_reconciliation(summary)


if __name__ == "__main__":
    main()
