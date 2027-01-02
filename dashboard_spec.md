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
