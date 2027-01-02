-- B5: Verify counts, means, and gaps for all 5 evidence checks
WITH delivered AS (
    SELECT
        city,
        cluster,
        category,
        delivery_minutes,
        CASE
            WHEN CAST(STRFTIME('%H', order_ts) AS INTEGER) BETWEEN 19 AND 21 THEN 1
            ELSE 0
        END AS is_evening
    FROM orders_clean
    WHERE status = 'delivered'
      AND delivery_minutes IS NOT NULL
),
checks AS (
    -- 1. Evening (19-21) vs All other day-parts
    SELECT
        'Evening (19-21) vs All other' AS check_name,
        SUM(CASE WHEN is_evening = 1 THEN 1 ELSE 0 END) AS n1,
        SUM(CASE WHEN is_evening = 0 THEN 1 ELSE 0 END) AS n2,
        ROUND(AVG(CASE WHEN is_evening = 1 THEN delivery_minutes END), 3) AS mean_seg,
        ROUND(AVG(CASE WHEN is_evening = 0 THEN delivery_minutes END), 3) AS mean_comp
    FROM delivered

    UNION ALL

    -- 2. Whitefield vs All other clusters
    SELECT
        'Whitefield vs All other clusters',
        SUM(CASE WHEN cluster = 'Whitefield' THEN 1 ELSE 0 END),
        SUM(CASE WHEN cluster != 'Whitefield' THEN 1 ELSE 0 END),
        ROUND(AVG(CASE WHEN cluster = 'Whitefield' THEN delivery_minutes END), 3),
        ROUND(AVG(CASE WHEN cluster != 'Whitefield' THEN delivery_minutes END), 3)
    FROM delivered

    UNION ALL

    -- 3. Mumbai x Fruits & Vegetables vs All other categories in Mumbai
    SELECT
        'Mumbai x F&V vs Other Mumbai cats',
        SUM(CASE WHEN city = 'Mumbai' AND category = 'Fruits & Vegetables' THEN 1 ELSE 0 END),
        SUM(CASE WHEN city = 'Mumbai' AND category != 'Fruits & Vegetables' THEN 1 ELSE 0 END),
        ROUND(AVG(CASE WHEN city = 'Mumbai' AND category = 'Fruits & Vegetables' THEN delivery_minutes END), 3),
        ROUND(AVG(CASE WHEN city = 'Mumbai' AND category != 'Fruits & Vegetables' THEN delivery_minutes END), 3)
    FROM delivered

    UNION ALL

    -- 4. Ice Cream & Frozen vs Grocery & Staples (All hours)
    SELECT
        'Ice Cream vs Grocery (All hours)',
        SUM(CASE WHEN category = 'Ice Cream & Frozen' THEN 1 ELSE 0 END),
        SUM(CASE WHEN category = 'Grocery & Staples' THEN 1 ELSE 0 END),
        ROUND(AVG(CASE WHEN category = 'Ice Cream & Frozen' THEN delivery_minutes END), 3),
        ROUND(AVG(CASE WHEN category = 'Grocery & Staples' THEN delivery_minutes END), 3)
    FROM delivered

    UNION ALL

    -- 5. Ice Cream & Frozen vs Grocery & Staples (Outside Evening 19-21)
    SELECT
        'Ice Cream vs Grocery (Outside Evening)',
        SUM(CASE WHEN is_evening = 0 AND category = 'Ice Cream & Frozen' THEN 1 ELSE 0 END),
        SUM(CASE WHEN is_evening = 0 AND category = 'Grocery & Staples' THEN 1 ELSE 0 END),
        ROUND(AVG(CASE WHEN is_evening = 0 AND category = 'Ice Cream & Frozen' THEN delivery_minutes END), 3),
        ROUND(AVG(CASE WHEN is_evening = 0 AND category = 'Grocery & Staples' THEN delivery_minutes END), 3)
    FROM delivered
)
SELECT
    check_name,
    n1,
    n2,
    mean_seg,
    mean_comp,
    ROUND(mean_seg - mean_comp, 3) AS gap
FROM checks;
