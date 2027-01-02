-- B1: SLA compliance and late orders (> 10 min) by day-part on cleaned, delivered orders
WITH daypart_orders AS (
    SELECT
        CASE
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 7 AND 10 THEN 'Morning'
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 11 AND 14 THEN 'Midday'
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 15 AND 18 THEN 'Afternoon'
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 19 AND 21 THEN 'Evening'
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 22 AND 23 THEN 'Night'
            ELSE 'Other'
        END AS day_part,
        CASE
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 7 AND 10 THEN 1
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 11 AND 14 THEN 2
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 15 AND 18 THEN 3
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 19 AND 21 THEN 4
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 22 AND 23 THEN 5
            ELSE 6
        END AS day_part_order,
        delivery_minutes
    FROM orders_clean
    WHERE status = 'delivered'
      AND delivery_minutes IS NOT NULL
)
SELECT
    day_part,
    COUNT(*) AS orders,
    SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) AS late_orders,
    ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
FROM daypart_orders
GROUP BY day_part, day_part_order
ORDER BY day_part_order;
