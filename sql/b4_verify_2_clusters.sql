-- 2. Cluster Excess Late Orders
WITH overall AS (
    SELECT 1.0 * SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) / COUNT(*) AS overall_late_rate
    FROM orders_clean
    WHERE status = 'delivered' AND delivery_minutes IS NOT NULL
),
clusters AS (
    SELECT
        cluster AS segment,
        COUNT(*) AS orders,
        SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) AS late_orders,
        ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
    FROM orders_clean
    WHERE status = 'delivered' AND delivery_minutes IS NOT NULL
    GROUP BY cluster
)
SELECT
    c.segment,
    c.orders,
    c.late_orders,
    c.compliance_pct,
    ROUND(c.late_orders - (c.orders * o.overall_late_rate), 2) AS excess_late_orders
FROM clusters c
CROSS JOIN overall o
ORDER BY excess_late_orders DESC;
