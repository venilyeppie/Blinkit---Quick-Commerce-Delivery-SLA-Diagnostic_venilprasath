-- E3. Extension (X1, distance): Compliance by distance_km bucket
-- Buckets: Under 1.0 km, 1.0 to 1.5 km (inclusive), Over 1.5 km

-- 1. All clusters (delivered orders with non-null delivery_minutes)
WITH bucketed AS (
  SELECT
    cluster,
    distance_km,
    delivery_minutes,
    CASE
      WHEN distance_km < 1.0 THEN 'Under 1.0 km'
      WHEN distance_km <= 1.5 THEN '1.0 to 1.5 km'
      ELSE 'Over 1.5 km'
    END AS distance_bucket
  FROM orders_clean
  WHERE status = 'delivered'
    AND delivery_minutes IS NOT NULL
)
SELECT
  distance_bucket,
  COUNT(*) AS delivered_orders,
  SUM(CASE WHEN delivery_minutes <= 10.0 THEN 1 ELSE 0 END) AS on_time_orders,
  ROUND(AVG(CASE WHEN delivery_minutes <= 10.0 THEN 100.0 ELSE 0.0 END), 2) AS compliance_pct,
  ROUND(AVG(delivery_minutes), 2) AS avg_minutes
FROM bucketed
GROUP BY distance_bucket
ORDER BY
  CASE distance_bucket
    WHEN 'Under 1.0 km' THEN 1
    WHEN '1.0 to 1.5 km' THEN 2
    ELSE 3
  END;

-- 2. Excluding weakest cluster (Whitefield)
WITH bucketed AS (
  SELECT
    cluster,
    distance_km,
    delivery_minutes,
    CASE
      WHEN distance_km < 1.0 THEN 'Under 1.0 km'
      WHEN distance_km <= 1.5 THEN '1.0 to 1.5 km'
      ELSE 'Over 1.5 km'
    END AS distance_bucket
  FROM orders_clean
  WHERE status = 'delivered'
    AND delivery_minutes IS NOT NULL
    AND cluster <> 'Whitefield'
)
SELECT
  distance_bucket,
  COUNT(*) AS delivered_orders,
  SUM(CASE WHEN delivery_minutes <= 10.0 THEN 1 ELSE 0 END) AS on_time_orders,
  ROUND(AVG(CASE WHEN delivery_minutes <= 10.0 THEN 100.0 ELSE 0.0 END), 2) AS compliance_pct,
  ROUND(AVG(delivery_minutes), 2) AS avg_minutes
FROM bucketed
GROUP BY distance_bucket
ORDER BY
  CASE distance_bucket
    WHEN 'Under 1.0 km' THEN 1
    WHEN '1.0 to 1.5 km' THEN 2
    ELSE 3
  END;
