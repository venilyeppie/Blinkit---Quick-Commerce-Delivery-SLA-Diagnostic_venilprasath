-- 1. Check all 6 categories (orders, late_orders, compliance_pct)
SELECT
    category,
    COUNT(*) AS orders,
    SUM(CASE WHEN delivery_minutes > 10 THEN 1 ELSE 0 END) AS late_orders,
    ROUND(100.0 * SUM(CASE WHEN delivery_minutes <= 10 THEN 1 ELSE 0 END) / COUNT(*), 2) AS compliance_pct
FROM orders_clean
WHERE status = 'delivered'
  AND delivery_minutes IS NOT NULL
GROUP BY category
ORDER BY compliance_pct ASC;
