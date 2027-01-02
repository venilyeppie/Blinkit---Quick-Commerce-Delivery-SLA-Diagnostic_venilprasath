-- B2: Rank dark-store clusters within each city from worst to best late rate (> 10 min)
WITH cluster_stats AS (
    SELECT
        city,
        cluster,
        COUNT(*) AS orders,
        SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) AS late_orders,
        ROUND(1.0 * SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) / COUNT(*), 6) AS late_rate,
        ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
    FROM orders_clean
    WHERE status = 'delivered'
      AND delivery_minutes IS NOT NULL
    GROUP BY city, cluster
)
SELECT
    city,
    cluster,
    orders,
    late_orders,
    compliance_pct,
    ROUND(100.0 * late_rate, 2) AS late_rate_pct,
    DENSE_RANK() OVER (
        PARTITION BY city
        ORDER BY late_rate DESC, late_orders DESC
    ) AS city_rank
FROM cluster_stats
ORDER BY city ASC, city_rank ASC;
