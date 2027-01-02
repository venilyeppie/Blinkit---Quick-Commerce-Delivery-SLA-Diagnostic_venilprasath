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
```


## B4. Top 3 Bottleneck Patterns
- Formula: `excess_late_orders = late_orders - (orders * overall_late_rate)`, where `overall_late_rate = 3,113 / 19,772` (`15.74%`).
- Selected the largest `excess_late_orders` segment from each family (`day_part`, `cluster`, and `city_x_category`), then ranked those three.
- Verified all three SQLite cross-checks (`b4_verify_1_dayparts.sql`, `b4_verify_2_clusters.sql`, and `b4_verify_3_city_category.sql`) against `orders_clean`; results matched the `pandas` output.

| Rank | Family | Segment | Orders | Late Orders | Compliance | Excess Late Orders | Pattern (1 sentence) | Hypothesis |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | Day-part | `Evening (19-21)` | 7,387 | 2,197 | 70.26% | 1,033.95 | Delivery compliance drops sharply to 70.26% during evening hours, generating 1,033.95 excess late orders across 7,387 orders. | Peak dinner demand collides with traffic congestion and tight rider supply, stretching dispatch and transit past 10 minutes. |
| 2 | Cluster | `Whitefield` | 2,478 | 633 | 74.46% | 242.85 | Whitefield posts 74.46% compliance with 242.85 excess late orders (633 late out of 2,478), making it the only Bengaluru cluster above expected delays. | Longer zone distances or picking/packing bottlenecks at the Whitefield dark store slow turnaround compared with other Bengaluru clusters. |
| 3 | City x Category | `Mumbai x Fruits & Vegetables` | 1,968 | 505 | 74.34% | 195.15 | Fresh produce in Mumbai records 74.34% compliance and 195.15 excess late orders (505 late out of 1,968), driving most of the category's delay drag. | Extra weighing, bagging, and quality checks on loose produce—paired with Mumbai evening rush—add prep time before rider handoff. |

```text
B4 Overall late rate: 15.74%

B4 Day-Part Excess Late Orders
segment            orders  late_orders  compliance_pct  excess_late_orders
Evening (19-21)      7387         2197           70.26             1033.95
Night (22-23)        1884          134           92.89             -162.63
Midday (11-14)       3253          240           92.62             -272.17
Morning (07-10)      3509          274           92.19             -278.47
Afternoon (15-18)    3739          268           92.83             -320.69

B4 Cluster Excess Late Orders
segment            orders  late_orders  compliance_pct  excess_late_orders
Whitefield           2478          633           74.46              242.85
Lower Parel          2534          420           83.43               21.03
Andheri West         2466          404           83.62               15.74
Powai                2460          402           83.66               14.69
Bandra               2487          405           83.72               13.43
Koramangala          2473          289           88.31             -100.36
Indiranagar          2399          276           88.50             -101.71
HSR Layout           2475          284           88.53             -105.68

B4 City x Category Excess Late Orders (Top 10)
segment                                orders  late_orders  compliance_pct  excess_late_orders
Mumbai x Fruits & Vegetables             1968          505           74.34              195.15
Bengaluru x Ice Cream & Frozen           1176          213           81.89               27.84
Mumbai x Ice Cream & Frozen              1211          191           84.23                0.33
Bengaluru x Dairy & Bakery               1451          225           84.49               -3.45
Mumbai x Personal Care & Household        934          143           84.69               -4.05
Bengaluru x Personal Care & Household     943          142           84.94               -6.47
Bengaluru x Grocery & Staples            2704          404           85.06              -21.73
Bengaluru x Snacks & Beverages           1645          231           85.96              -28.00
Mumbai x Snacks & Beverages              1648          228           86.17              -31.47
Bengaluru x Fruits & Vegetables          1906          267           85.99              -33.09

B4 Top 3 Bottlenecks (1 per family)
rank  family           segment                       orders  late_orders  compliance_pct  excess_late_orders
   1  day_part         Evening (19-21)                 7387         2197           70.26             1033.95
   2  cluster          Whitefield                      2478          633           74.46              242.85
   3  city_x_category  Mumbai x Fruits & Vegetables    1968          505           74.34              195.15
```   


## B5. Evidence Check (Mean-Minute Gap & 95% CI)
- Formulas: `gap = mean_minutes(segment) - mean_minutes(comparison)`, `SE = sqrt(s1^2/n1 + s2^2/n2)` (sample `ddof=1`), `95% CI = gap ± 1.96 * SE`.
- Verified sample sizes (`n1`, `n2`), group means (`mean_seg`, `mean_comp`), and `gap` values with SQLite (`b5_verify_evidence_checks.sql`) against `orders_clean`; results matched the `pandas` output (with a `0.001` rounding difference on Whitefield: `1.341` in SQLite vs. `1.342` in `pandas`).

```text
B5 Evidence Checks (mean-minute gap & 95% CI)
check                                    comparison                        n1     n2  mean_seg  mean_comp     gap     se  ci_95_low  ci_95_high  includes_zero
Evening (19-21)                          All other day-parts             7387  12385     8.981      6.904   2.077  0.039      2.001       2.153          False
Whitefield                               All other clusters              2478  17294     8.853      7.512   1.342  0.055      1.233       1.450          False
Mumbai x Fruits & Vegetables             All other categories in Mumbai  1968   7979     8.757      7.431   1.326  0.064      1.201       1.451          False
Ice Cream & Frozen vs Grocery & Staples  All hours                       2387   5429     7.773      7.543   0.230  0.067      0.098       0.361          False
Ice Cream & Frozen vs Grocery & Staples  Outside Evening (19-21)         1201   3441     6.672      6.782  -0.110  0.069     -0.245       0.024           True
```


## C1. Five Worksheets

| Worksheet | Question Answered | Chart Type | Columns Shelf | Rows Shelf | Marks (Colour) | Filters | Values the View Shows |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1. Compliance KPI | Is overall SLA compliance (<= 10 min) meeting the 90.0% target? | KPI / BAN (Text) | (None) | `AGG(Compliance %)` | Target status: Green (`>= 90.0%`), Red (`< 90.0%`) | `status = 'delivered'`, `delivery_minutes IS NOT NULL` | `84.26%` compliance (`16,659` on-time / `3,113` late of `19,772` orders; `-5.74 pp` vs. `90.0%` target) |
| 2. Compliance by Week | How has SLA compliance trended across weeks 1–4? | Line Chart | `ATTR(week_no)` (Discrete) | `AGG(Compliance %)` | Reference/threshold line at `90.0%`; optional trend color | `status = 'delivered'`, `delivery_minutes IS NOT NULL` | `Week 1 (ISO 44)` `86.51%` (`4,270` / `4,936`), `Week 2 (ISO 45)` `85.52%` (`4,242` / `4,960`), `Week 3 (ISO 46)` `83.73%` (`4,132` / `4,935`), `Week 4 (ISO 47)` `81.26%` (`4,015` / `4,941`) |
| 3. Compliance by Day-Part | Which time-of-day windows miss the 90.0% SLA target? | Horizontal Bar Chart | `AGG(Compliance %)` | `day_part` (Sorted asc) | Target status: Green (`>= 90.0%`), Red (`< 90.0%`) | `status = 'delivered'`, `delivery_minutes IS NOT NULL` | `Evening (19-21)` `70.26%` (`2,197` late / `7,387`), `Morning (07-10)` `92.19%` (`274` / `3,509`), `Midday (11-14)` `92.62%` (`240` / `3,253`), `Afternoon (15-18)` `92.83%` (`268` / `3,739`), `Night (22-23)` `92.89%` (`134` / `1,884`) |
| 4. Compliance by Cluster | Which dark-store clusters fall below the 90.0% target? | Horizontal Bar Chart | `AGG(Compliance %)` | `cluster` (Sorted asc) | `Compliance >= 0.90` -> Green (`>= 90.0%`), Red (`< 90.0%`) | `status = 'delivered'`, `delivery_minutes IS NOT NULL` | `Whitefield` `74.46%` (`633` late / `2,478`), `Lower Parel` `83.43%` (`420` / `2,534`), `Andheri West` `83.62%` (`404` / `2,466`), `Powai` `83.66%` (`402` / `2,460`), `Bandra` `83.72%` (`405` / `2,487`), `Koramangala` `88.31%` (`289` / `2,473`), `Indiranagar` `88.50%` (`276` / `2,399`), `HSR Layout` `88.53%` (`284` / `2,475`) |
| 5. Compliance by Category | Which product categories have the lowest SLA compliance? | Horizontal Bar Chart | `AGG(Compliance %)` | `category` (Sorted asc) | Target status: Green (`>= 90.0%`), Red (`< 90.0%`) | `status = 'delivered'`, `delivery_minutes IS NOT NULL` | `Fruits & Vegetables` `80.07%` (`772` late / `3,874`), `Ice Cream & Frozen` `83.07%` (`404` / `2,387`), `Personal Care & Household` `84.82%` (`285` / `1,877`), `Grocery & Staples` `85.56%` (`784` / `5,429`), `Dairy & Bakery` `85.95%` (`409` / `2,912`), `Snacks & Beverages` `86.06%` (`459` / `3,293`) |


## C2. Interactivity

### 1. Global City Filter
- **Field:** `city` (`All`, `Bengaluru`, `Mumbai`)
- **Control Type:** Single-value dropdown (with `(All)` option enabled)
- **Scope:** *Apply to Worksheets → All Using This Data Source* (updates all 5 worksheets: Compliance KPI, Compliance by Week, Compliance by Day-Part, Compliance by Cluster, and Compliance by Category).
- **Default State:** `(All)` (shows all `19,772` delivered orders across both cities).

### 2. Top-N Parameter (Cluster Chart)
- **Parameter Name:** `Top N Clusters`
- **Data Type:** Integer
- **Current Value:** `5`
- **Allowable Values:** Range — Minimum `3`, Maximum `8`, Step size `1`
- **Implementation:** Applied as a *Top* filter on `cluster` in **Worksheet 4 (`Compliance by Cluster`)**, using the calculated field:
  ```text
  [Excess Late Orders] = SUM(IF [delivery_minutes] > 10 THEN 1 ELSE 0 END)
                         - (COUNT([order_id]) * {FIXED : AVG(IF [delivery_minutes] > 10 THEN 1.0 ELSE 0.0 END)})
  ```                       

## C3. Layout and Refresh

### Placement Order (1200 x 768 Canvas)

1. **Header + City filter + Top-N parameter** — Top bar (`0, 0, 1200, 64`). Lets users filter all charts before reading the numbers.
2. **Compliance KPI (`84.26%` vs `90.0%` target)** — Top-left (`0, 64, 300, 220`). Shows the main SLA gap (`-5.74 pp`) first.
3. **Compliance by Week (Weeks 1–4)** — Top-right (`300, 64, 900, 220`). Shows the 4-week drop (`86.51%` to `81.26%`) next to the KPI.
4. **Compliance by Day-Part** — Mid-left (`0, 284, 600, 260`). Highlights the biggest delay driver (`Evening 19-21` at `70.26%`).
5. **Compliance by Cluster (Top-N)** — Mid-right (`600, 284, 600, 260`). Places location delays (`Whitefield` at `74.46%`) beside time delays.
6. **Compliance by Category** — Bottom strip (`0, 544, 1200, 224`). Shows category mix (`Fruits & Vegetables` at `80.07%`) last.


## D1. First-read prompt

**Task:** Do a first check of `orders_raw.csv` for our Blinkit 10-minute delivery SLA project.

**Context:** Columns are `order_id`, `customer_id`, `store_id`, `order_ts` (date/time), `category`, `items` (number), `order_value_inr`, `distance_km`, `delivery_minutes`, `status` (such as delivered, cancelled, returned), `city`, and `cluster`. An order is on time if `delivery_minutes <= 10` and `status == 'delivered'`.

**Constraints:** Use only these columns. Run code for every number—do not guess or do math in your head. Write down any assumptions clearly. If a number cannot be calculated from the file, say so.

**Format:**
1. Row count, column count, and date range.
2. Quick profile of each column (data type, missing values, unique counts).
3. Data quality issues (duplicates, negative or weird values, missing times).
4. Three headline SLA numbers with the exact code used.
5. Questions to ask the data owner.



## D2. Audit a draft

1. **Wrong total orders**
   * Claim: "20,702 orders from 2 to 29 November 2026."
   * Reality: There are **20,432** orders (19,772 delivered, 660 cancelled). The dates are right.
   * Proof: `df.shape[0]`
   * Error type: Hallucinated figure

2. **Wrong Mumbai count**
   * Claim: "Mumbai delivered 3,380 orders."
   * Reality: Mumbai actually delivered **9,947** orders.
   * Proof: `df[(df["city"] == "Mumbai") & (df["status"] == "delivered")].shape[0]`
   * Error type: Wrong count

3. **Made-up satisfaction score**
   * Claim: "Average customer satisfaction is 4.2 out of 5."
   * Reality: There is **no rating or satisfaction column** in the file, so this cannot be calculated.
   * Proof: `df.columns.tolist()`
   * Error type: Fabricated metric

4. **Average hides late orders**
   * Claim: "Average delivery is 7.7 minutes, so almost every order is on time."
   * Reality: Even though the average is 7.68 min, only **84.26%** are on time—**15.74%** (3,113 orders) are still late.
   * Proof: `(df[df["status"] == "delivered"]["delivery_minutes"] <= 10).mean() * 100`
   * Error type: Misinterpretation

5. **Wrong fastest delivery**
   * Claim: "The fastest delivery took 1.0 minute, a new record."
   * Reality: The fastest delivery is **2.6 minutes**, and there is no past data to call it a record.
   * Proof: `df[df["status"] == "delivered"]["delivery_minutes"].min()`
   * Error type: Wrong figure

6. **Wrong math on the drop**
   * Claim: "Compliance fell from 86.5% to 81.3%, a 12-point drop."
   * Reality: `86.51% - 81.26%` is a **5.25-point drop**, not 12 points.
   * Proof: `wk.loc[4, "compliance_pct"] - wk.loc[1, "compliance_pct"]`
   * Error type: Arithmetic error

7. **Guessing the cause**
   * Claim: "Late deliveries are caused by a shortage of riders."
   * Reality: There is **no rider or staffing data** in the file, so you cannot prove that.
   * Proof: `df.columns.tolist()`
   * Error type: Unsupported causal inference

8. **Overreacting without proof**
   * Claim: "Delays are skyrocketing everywhere, so close the worst cluster."
   * Reality: Compliance varies by cluster (`74.46%` to `88.53%`), and there is **no revenue or cost data** to justify closing a cluster.
   * Proof: `df[df["status"] == "delivered"].groupby("cluster")["delivery_minutes"].apply(lambda s: (s <= 10).mean() * 100).sort_values()`
   * Error type: Unsupported recommendation


## D3. Reusable pipeline

=== A1 RECONCILIATION ===
Raw rows: 20702 | Clean rows: 20432 | Diff: -270
Raw status: delivered=20034, cancelled=668
Clean status: delivered=19772, cancelled=660
Delivered with non-null delivery_minutes: 19772

=== A3 COMPLIANCE SUMMARY ===
Overall SLA (<= 10m): 84.26% (16659/19772)
By city:
  Bengaluru: 84.92% (8343/9825)
  Mumbai: 83.60% (8316/9947)
Worst cluster: Whitefield (74.46%)


## E1. Decision memo
**To:** Operations Director  
**From:** Analytics & Data Intelligence  
**Date:** 2026-12-30  
**Subject:** Blinkit 10-Minute SLA Compliance (2–29 November 2026)

## Decision Required
Approve a targeted SLA recovery plan for Evening (19:00–21:00) orders and Whitefield to narrow the 5.74 percentage-point gap against the 90.0% target (<= 10 minutes), while keeping all eight dark-store clusters open.

## What We Found
Across 19,772 delivered orders (out of 20,432 cleaned orders), overall SLA compliance is 84.26% vs. the 90.0% target (-5.74 pp). Three patterns stand out:
- **Day-part skew (not a whole-day bottleneck):** Evening (19:00–21:00) falls to 70.26% vs. the 90.0% target, whereas Morning (92.19%), Midday (92.62%), Afternoon (92.83%), and Night (92.89%) all exceed 90.0%.
- **4-week decline:** Compliance dropped from 86.51% (Week 1) to 81.26% (Week 4), a -5.25 pp change vs. Week 1 and -8.74 pp vs. the 90.0% target.
- **Cluster skew (not a city-wide collapse):** Bengaluru (84.92%) and Mumbai (83.60%) are both below 90.0%, but Whitefield (74.46%) is the primary outlier (-9.80 pp vs. the 84.26% portfolio average; next-lowest cluster is Lower Parel at 83.43%).

## Evidence

| Pattern | Verified Metric | Comparison / Benchmark | Interpretation |
| :--- | :--- | :--- | :--- |
| Day-part compliance | Evening (19–21): 70.26% (2,197 late / 7,387) | 90.0% target (-19.74 pp); Night: 92.89% | True bottleneck; off-peak day-parts are not bottlenecks |
| 4-week trend | Week 1: 86.51% -> Week 4: 81.26% | -5.25 pp vs. Week 1; -8.74 pp vs. 90.0% target | Sustained weekly erosion across all four weeks |
| Cluster skew | Whitefield: 74.46% (633 late / 2,478) | 84.26% portfolio avg (-9.80 pp); 90.0% target | Worst cluster, but closure is unsupported without economics |

## Recommendation
- **Rebalance** Evening (19:00–21:00) dispatch capacity and slot caps in Whitefield — Owner: Bengaluru Regional Ops Lead — Due: 2027-01-06.
- **Audit** Fruits & Vegetables picking/packing flow (80.07% vs. 90.0% target) — Owner: Dark Store Ops Manager — Due: 2027-01-10.
- **Retain** all eight clusters (reject closure recommendation) pending margin and capacity review — Owner: Operations Director — Due: 2027-01-15.

## Next Steps
- Pull rider shift logs, prep timestamps, and promotion calendars; cause unknown for Evening and 4-week declines from `orders_clean.csv` alone.
- Re-run `pipeline.py` weekly to verify Week 5+ compliance against the 90.0% SLA target.

## Limitations
Covers 2–29 November 2026 only; excludes 660 cancelled orders from SLA timing; no staffing, rating, or profit-margin fields exist (cause unknown).


## E2. Explainer

* **What "84% compliance" means:** Out of `19,772` delivered orders (2–29 November 2026), `16,659` arrived in **10 minutes or less** (`84.26%`). The remaining `3,113` (`15.74%`) missed the promise, leaving the network **5.74 percentage points short** of the `90.0%` SLA target.
* **Why an average under 8 minutes doesn't answer the promise:** The average delivery time is `7.68` minutes, which sounds fast. However, quick orders down to `2.6` minutes pull the average down and hide peak delays. During **Evening (19:00–21:00)**, compliance drops to `70.26%` (`2,197` late), and **Whitefield** drops to `74.46%` (`633` late). A `7.68`-minute average can look healthy while nearly 3 in 10 evening customers wait too long.
* **What a 95% interval tells you:** Instead of one single number, it shows a realistic range for a store's typical performance. A **narrow range** signals steady, predictable deliveries; a **wide range** shows big swings between quiet hours (above `92%`) and evening rushes (`70.26%`). It highlights inconsistency, though it cannot guarantee every order arrives on time or prove why delays happen.



## E3. Extension — X1: Distance-Bucket Analysis

| Distance Bucket | All Delivered (`19,772`) | All On-Time | All Compliance | All Avg Min | Excl. Whitefield (`17,294`) | Excl. WF On-Time | Excl. WF Compliance | Excl. WF Avg Min | Change (pp) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Under 1.0 km** | 10,339 | 9,413 | 91.04% | 6.80 | 10,023 | 9,129 | 91.08% | 6.78 | +0.04 |
| **1.0 to 1.5 km** | 5,545 | 4,548 | 82.02% | 8.15 | 4,822 | 3,933 | 81.56% | 8.19 | -0.46 |
| **Over 1.5 km** | 3,888 | 2,698 | 69.39% | 9.36 | 2,449 | 1,752 | 71.54% | 9.16 | +2.15 |

---

### Key Calculations Explained

1. **Whitefield's Share of `Over 1.5 km` Orders (`1,439` / `37.01%`)**
   * All clusters (`Over 1.5 km`): `3,888` delivered orders
   * Excluding Whitefield (`Over 1.5 km`): `2,449` delivered orders
   * Difference: `3,888 - 2,449 = 1,439` Whitefield orders (`1,439 / 3,888 = 37.01%`)
   * Other buckets: `10,339 - 10,023 = 316` (`Under 1.0 km`) and `5,545 - 4,822 = 723` (`1.0 to 1.5 km`), totaling `2,478` Whitefield delivered orders (`19,772 - 17,294 = 2,478`).

2. **Overall Compliance Lift Excluding Whitefield (`+1.40 pp`)**
   * All clusters: `16,659 / 19,772 = 84.26%`
   * Excluding Whitefield: `14,814 / 17,294 = 85.66%`
   * Difference: `85.66% - 84.26% = +1.40 pp`

---

### Conclusion
**Yes — distance is a bottleneck in its own right.**
* **Short-haul (`Under 1.0 km`)** is the only bucket meeting the 90.0% SLA target (`91.04%` overall; `91.08%` without Whitefield).
* **Every non-short-haul bucket (`>= 1.0 km`) still misses the 90.0% target** even after removing Whitefield: `1.0 to 1.5 km` stays at `81.56%` (`-8.44 pp` vs. target) and `Over 1.5 km` stays at `71.54%` (`-18.46 pp` vs. target).
* **Whitefield compounds the problem** because it accounts for `37.01%` of all `Over 1.5 km` orders (`1,439 / 3,888`), pulling the long-distance bucket down by `2.15 pp` and overall compliance down by `1.40 pp`.

**Operational takeaway:** Fixing Whitefield alone will not bring SLA compliance to 90.0%; pair cluster and Evening (19:00–21:00) interventions with distance-based controls for orders over `1.0 km`.


## E4. AI-Use Log

Gemini assisted with coding, SQL, and documentation for this Blinkit 10-minute SLA project (2–29 November 2026). All outputs were executed and verified in Google Colab, SQLite, and GitHub (`main` branch).

| Tool | Task | Prompt Summary | What It Got Wrong | What You Changed |
| :--- | :--- | :--- | :--- | :--- |
| Gemini | `clean.py` (A1) | Clean raw orders and reconcile against `dark_stores.csv`. | Initial draft lacked strict merge/status validation checks. | Added `store_id` `many_to_one` merge checks, `test_01` removal, and reconciliation summary (`20,702` → `20,432`). |
| Gemini | `analysis.py` (A3) | Load `orders_clean.csv` into `qc.db` and compare SQL vs. pandas SLA. | Needed relative-path SQL file runner and diff checks. | Added `load_sqlite`, `run_sql_file`, and max absolute difference checks against `sql/a3_*.sql`. |
| Gemini | `pipeline.py` (D3) | Build a reusable entry-point pipeline and Colab wrapper. | Missed `CITY_MAP` normalization, `test` row filtering, and hit `NameError: __file__` in Colab cells. | Added `CITY_MAP`, store merge, `runpy` wrapper with `Path.cwd()` fallback, and verified via `!python pipeline.py`. |
| Gemini | E1 Memo | Draft ≤400-word memo with required sections. | Initial script lacked local CSV path. | Supplied verified metrics; checked 299-word count. |
| Gemini | E3 (X1) SQL | Write `CASE WHEN` distance-bucket queries. | Assumed distance alone wasn't a bottleneck. | Ran `sql/e3_distance_buckets.sql` in SQLite; revised conclusion (`>= 1.0 km` misses 90%). |
| Gemini | E5 / `README.md` | Align layout table, SQL headers, and run order on `main`. | Omitted `sql/e3_distance_buckets.sql` and verification SQL files in early drafts. | Listed all 13 `sql/*.sql` files, `dashboard_spec.md`, and `make_data.py` → `clean.py` → `pipeline.py` → `analysis.py` order. |

### Validation Note
- **Sources:** `make_data.py` (unchanged), `orders_raw.csv` (20,702 rows), `dark_stores.csv`, `orders_clean.csv` (20,432 rows; 19,772 delivered; 660 cancelled), and `qc.db`.
- **AI Usage:** Gemini for `clean.py`, `analysis.py`, `pipeline.py`, SQL checks, E1/E3 drafts, and E4/E5 documentation.
- **Manual Checks:** Ran `clean.py`, `pipeline.py`, `analysis.py`, and `sql/*.sql` queries; verified counts, word limits, and repository layout parity on `main`.
- **Changes Made:** Kept `make_data.py` untouched, fixed Colab `__file__` handling in `pipeline.py`, noted `pipeline.py` (`order_id` dedup / `city != "test"`) vs. `clean.py` (`customer_id != "test_01"`) differences, and updated E3/E5 references.
- **Analysis Limits:** Covers 2–29 Nov 2026 only; excludes 660 cancelled orders; no staffing, prep-time, or profit-margin fields (root causes remain unconfirmed).


## E5. Repository Quality & Run Order

### Files on `main`
- `make_data.py` — Supplied data generator (unchanged; creates `dark_stores.csv` and `orders_raw.csv`).
- `clean.py` — Cleans raw orders and creates `orders_clean.csv` (20,432 rows).
- `pipeline.py` — Runs cleaning, reconciliation, and compliance summary.
- `analysis.py` — Loads `qc.db` and runs SQL vs. pandas checks.
- `dashboard_spec.md` — Tableau dashboard specification (5 worksheets, City filter, Top-N parameter).
- `README.md` — Labels E1–E4 in order with matching metrics (`84.26%` overall, `70.26%` Evening, `74.46%` Whitefield).
- `sql/` (each opens with a question comment):
  - `a3_overall.sql` — Overall SLA compliance baseline.
  - `a3_by_city.sql` — SLA compliance by city.
  - `a3_by_week.sql` — Weekly SLA compliance trend (Weeks 1–4).
  - `b1_time_of_day.sql` — SLA compliance and late orders by day-part.
  - `b2_cluster_rank.sql` — Cluster ranking within each city by late rate.
  - `b3_verify_1_categories.sql` — Cross-check for category compliance.
  - `b3_verify_2_city_split.sql` — Cross-check for city split on weakest categories.
  - `b3_verify_3_evening_split.sql` — Cross-check for Evening vs. other hours on weakest categories.
  - `b4_verify_1_dayparts.sql` — Cross-check for day-part excess late orders.
  - `b4_verify_2_clusters.sql` — Cross-check for cluster excess late orders.
  - `b4_verify_3_city_category.sql` — Cross-check for city × category excess late orders.
  - `b5_verify_evidence_checks.sql` — Cross-check for B5 mean-minute gap and CI inputs.
  - `e3_distance_buckets.sql` — X1 distance-bucket compliance (all clusters vs. excluding Whitefield).

### Clean-Checkout Run Order
1. `python make_data.py`
2. `python clean.py`
3. `python pipeline.py`
4. `python analysis.py` (and run `sql/e3_distance_buckets.sql` in SQLite).

### Quality Checks
- Relative paths only (no `/content/` or local paths).
- No secrets, unused code, or commented-out script files.
