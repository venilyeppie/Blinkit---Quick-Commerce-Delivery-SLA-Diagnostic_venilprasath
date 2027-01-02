-- 3. Check Evening (19-21) vs Other hours
SELECT
    category,
    CASE
        WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 19 AND 21 THEN 'Evening (19-21)'
        ELSE 'Other hours'
    END AS time_bucket,
    COUNT(*) AS orders,
    ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
FROM orders_clean
WHERE status = 'delivered'
  AND delivery_minutes IS NOT NULL
  AND category IN ('Fruits & Vegetables', 'Ice Cream & Frozen')
GROUP BY category, time_bucket
ORDER BY category, time_bucket;
