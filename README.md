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
```

## A3. Baseline in SQL and pandas
- Loaded `orders_clean.csv` into SQLite (`qc.db`) and executed `sql/a3_overall.sql`, `sql/a3_by_city.sql`, and `sql/a3_by_week.sql`.
- `STRFTIME('%W', order_ts)` returns weeks `44` to `47`, mapped here to `week_no` `1` to `4` (2 to 29 Nov 2026).
- Reproduced overall and by-city SLA compliance (`<= 10` minutes) in `analysis.py` using `pandas`; SQL and `pandas` match (`0.00` pp difference).

```text
A3 SQL Overall
 delivered_orders  on_time_orders  compliance_pct
            19772           16659           84.26

A3 pandas Overall
 delivered_orders  on_time_orders  compliance_pct
            19772           16659           84.26

A3 SQL By City
     city  delivered_orders  on_time_orders  compliance_pct
Bengaluru              9825            8343           84.92
   Mumbai              9947            8316           83.60

A3 pandas By City
     city  delivered_orders  on_time_orders  compliance_pct
Bengaluru              9825            8343           84.92
   Mumbai              9947            8316           83.60

A3 SQL By Week (1..4)
 iso_week_no  week_no  delivered_orders  on_time_orders  compliance_pct
          44        1              4936            4270           86.51
          45        2              4960            4242           85.52
          46        3              4935            4132           83.73
          47        4              4941            4015           81.26

Max absolute diff overall: 0.0000 pp | by city: 0.0000 pp
```

## A4. Stakeholders

### Interest vs. Influence Grid

| Quadrant | Roles | Quadrant Action |
| :--- | :--- | :--- |
| **Manage Closely** (High Interest, High Influence) | Regional operations director | Engage closely, align on SLA targets, and review bottleneck actions weekly |
| **Keep Satisfied** (Low Interest, High Influence) | Finance | Share concise INR cost/penalty hypotheses and keep informed without daily noise |
| **Keep Informed** (High Interest, Low Influence) | City operations heads, Dark-store managers | Share clear city/cluster/hour compliance views and practical store-level checklists |
| **Monitor / Maintain** (Low Interest, Low Influence) | Data team | Maintain reproducible SQL/pandas scripts, data checks, and versioned outputs |

### Ask / Need / Build (Director's Request)

| Ask | Need | Build |
| :--- | :--- | :--- |
| Identify why 10-minute delivery compliance is falling in Mumbai and Bengaluru and where the biggest misses sit | A verified baseline, segment breakdown, and top 3 bottleneck hypotheses across cities, clusters, hours, and categories | Reproducible SQLite + pandas SLA diagnostic pipeline, `dashboard_spec.md` (5 worksheets, City filter, Top-N parameter), and an operations memo |

**Need sentence:** The regional operations director needs to review SLA compliance and top bottleneck rankings weekly so that Mumbai and Bengaluru can recover toward the 90% target.


## B1. By Time of Day (SQL)
- Buckets cleaned, delivered orders (`delivery_minutes > 10` = late, `<= 10` = on time) using integer `STRFTIME('%H', order_ts)` in `sql/b1_time_of_day.sql`.
- all 19,772 delivered orders fall within 07:00–23:59.

```text
B1 SQL By Day-Part
 day_part  orders  late_orders  compliance_pct
  Morning    3509          274           92.19
   Midday    3253          240           92.62
Afternoon    3739          268           92.83
  Evening    7387         2197           70.26
    Night    1884          134           92.89
  ```  


  ## B2. By Dark-Store Cluster (SQL)
- Uses a `cluster_stats` CTE and `DENSE_RANK() OVER (PARTITION BY city ORDER BY late_rate DESC, late_orders DESC)` in `sql/b2_cluster_rank.sql` so rank `1` is the worst late rate inside each city; `cluster ASC` was removed from `ORDER BY` since no clusters tied on late rate or late orders.

```text
B2 SQL By Cluster Rank
     city       cluster  orders  late_orders  compliance_pct  late_rate_pct  city_rank
Bengaluru    Whitefield    2478          633           74.46          25.54          1
Bengaluru   Koramangala    2473          289           88.31          11.69          2
Bengaluru   Indiranagar    2399          276           88.50          11.50          3
Bengaluru    HSR Layout    2475          284           88.53          11.47          4
   Mumbai  Lower Parel    2534          420           83.43          16.57          1
   Mumbai  Andheri West    2466          404           83.62          16.38          2
   Mumbai        Powai    2460          402           83.66          16.34          3
   Mumbai        Bandra    2487          405           83.72          16.28          4
```


## B3. By Category (pandas)
- Computed SLA compliance (`<= 10` min) per product category in `analysis.py`, then tested the two weakest categories (`Fruits & Vegetables` and `Ice Cream & Frozen`) with `pivot_table` across `city` and `Evening (19-21)` vs. `Other hours`.
- Verified all three SQLite cross-checks (`b3_verify_1_categories.sql`, `b3_verify_2_city_split.sql`, and `b3_verify_3_evening_split.sql`) against `orders_clean`; results matched the `pandas` output.

```text
B3 pandas By Category (worst to best)
category                   orders  late_orders  compliance_pct
Fruits & Vegetables          3874          772           80.07
Ice Cream & Frozen           2387          404           83.07
Personal Care & Household    1877          285           84.82
Grocery & Staples            5429          784           85.56
Dairy & Bakery               2912          409           85.95
Snacks & Beverages           3293          459           86.06

B3 Weakest Two Categories: City Split (compliance_pct)
category             Bengaluru  Mumbai
Fruits & Vegetables      85.99   74.34
Ice Cream & Frozen       81.89   84.23

B3 Weakest Two Categories: Evening (19-21) vs Other Hours (compliance_pct)
category             Evening (19-21)  Other hours
Fruits & Vegetables            61.35        88.77
Ice Cream & Frozen             72.34        93.67
