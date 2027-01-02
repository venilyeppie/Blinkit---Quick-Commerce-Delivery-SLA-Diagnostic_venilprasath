-- A3: SLA compliance by week (STRFTIME('%W') maps 44..47 -> weeks 1..4)
SELECT
    CAST(STRFTIME('%W', order_ts) AS INTEGER) AS iso_week_no,
    CAST(STRFTIME('%W', order_ts) AS INTEGER) - 43 AS week_no,
    COUNT(*) AS delivered_orders,
    SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) AS on_time_orders,
    ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
FROM orders_clean
WHERE status = 'delivered'
  AND delivery_minutes IS NOT NULL
GROUP BY iso_week_no, week_no
ORDER BY week_no;