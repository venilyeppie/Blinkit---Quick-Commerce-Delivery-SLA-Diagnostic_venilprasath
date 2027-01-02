-- 2. Check City Split for the two weakest categories
SELECT
    category,
    city,
    COUNT(*) AS orders,
    ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
FROM orders_clean
WHERE status = 'delivered'
  AND delivery_minutes IS NOT NULL
  AND category IN ('Fruits & Vegetables', 'Ice Cream & Frozen')
GROUP BY category, city
ORDER BY category, city;
