-- 3. City x Category Excess Late Orders (Top 10)
WITH overall AS (
    SELECT 1.0 * SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) / COUNT(*) AS overall_late_rate
    FROM orders_clean
    WHERE status = 'delivered' AND delivery_minutes IS NOT NULL
),
city_cat AS (
    SELECT
        city || ' x ' || category AS segment,
        COUNT(*) AS orders,
        SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) AS late_orders,
        ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
    FROM orders_clean
    WHERE status = 'delivered' AND delivery_minutes IS NOT NULL
    GROUP BY city, category
)
SELECT
    cc.segment,
    cc.orders,
    cc.late_orders,
    cc.compliance_pct,
    ROUND(cc.late_orders - (cc.orders * o.overall_late_rate), 2) AS excess_late_orders
FROM city_cat cc
CROSS JOIN overall o
ORDER BY excess_late_orders DESC
LIMIT 10;
