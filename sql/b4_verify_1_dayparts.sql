-- 1. Day-Part Excess Late Orders
WITH overall AS (
    SELECT 1.0 * SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) / COUNT(*) AS overall_late_rate
    FROM orders_clean
    WHERE status = 'delivered' AND delivery_minutes IS NOT NULL
),
day_parts AS (
    SELECT
        CASE
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 7 AND 10 THEN 'Morning (07-10)'
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 11 AND 14 THEN 'Midday (11-14)'
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 15 AND 18 THEN 'Afternoon (15-18)'
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 19 AND 21 THEN 'Evening (19-21)'
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 22 AND 23 THEN 'Night (22-23)'
            ELSE 'Other'
        END AS segment,
        COUNT(*) AS orders,
        SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) AS late_orders,
        ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
    FROM orders_clean
    WHERE status = 'delivered' AND delivery_minutes IS NOT NULL
    GROUP BY segment
)
SELECT
    d.segment,
    d.orders,
    d.late_orders,
    d.compliance_pct,
    ROUND(d.late_orders - (d.orders * o.overall_late_rate), 2) AS excess_late_orders
FROM day_parts d
CROSS JOIN overall o
ORDER BY excess_late_orders DESC;
