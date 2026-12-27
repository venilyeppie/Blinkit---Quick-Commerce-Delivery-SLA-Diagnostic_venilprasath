## A1. Clean the Data
- Reconciliation summary:
  - `raw_rows`: 20702
  - `duplicates_removed`: 240
  - `test_records_removed`: 30
  - `clean_rows`: 20432
  - `cancelled`: 660
  - `delivered`: 19772
- Impact if each step were skipped:
  - Deduplication: Total rows and delivered order counts would be inflated by 240 exact duplicate records, skewing volume and SLA weights.
  - Test-record removal: 30 synthetic test_01 rows (including 1.0-minute deliveries) would remain in the dataset and artificially lift SLA compliance.
  - Store metadata merge: Raw city spelling/casing variants (and 'test') would fragment city groupings and leave cluster missing.

## A2. KPI Card — SLA Compliance
- **Name:** SLA Compliance
- **Definition:** Share of delivered orders completed within the 10-minute quick-commerce SLA
- **Question Answered:** What share of completed deliveries meet the 10-minute SLA overall and across cities, weeks, clusters, hours, and categories?
- **Formula:** `COUNT(delivered orders with delivery_minutes <= 10) / COUNT(all delivered orders)`
- **Counted On:** Cleaned delivered orders (`status = 'delivered'` and non-null `delivery_minutes`, excluding duplicates, `test_01`, and cancelled orders)
- **Cut By:** City, week (`STRFTIME('%W')`), dark-store cluster, time-of-day hour bucket, and product category
- **Target:** 90% in every city
- **Starting Point:** 2 to 29 Nov 2026 (4 weeks, 16 dark stores, 8 clusters)
- **Owner:** Regional operations analytics team
- **Source:** `orders_clean.csv` (from `orders_raw.csv` merged with `dark_stores.csv` on `store_id`)

### A2 Boundary Check & Pasted Output
- Delivered orders: 19,772
- Orders at exactly 10.0 minutes: 173
- Compliance (`<= 10`): 16,659 / 19,772 = 84.26%
- Compliance (`< 10`): 16,486 / 19,772 = 83.38%
- Published version: `<= 10` (matches the brief's on-time rule). Keeping `<= 10` instead of `< 10` matters because the 173 orders at exactly 10.0 minutes flip sides, shifting compliance by 0.88 percentage points and affecting how close a city or cluster sits to the 90% target.

```text
delivered_orders: 19772
exact_10_0_orders: 173
compliance_`<= 10`: 16659/19772 = 84.26%
compliance_`< 10`: 16486/19772 = 83.38%
