USE olist_sla_db;

TRUNCATE TABLE seller_performance;

INSERT INTO seller_performance (
    seller_id,
    seller_city,
    seller_state,
    total_orders,
    on_time_deliveries,
    late_deliveries,
    sla_compliance_rate,
    avg_delivery_days
)
SELECT 
    seller_id,
    seller_city,
    seller_state,
    COUNT(DISTINCT order_id) as total_orders,
    COUNT(DISTINCT CASE WHEN sla_breach_flag = 0 THEN order_id END) as on_time_deliveries,
    COUNT(DISTINCT CASE WHEN sla_breach_flag = 1 THEN order_id END) as late_deliveries,
    ROUND(100 * COUNT(DISTINCT CASE WHEN sla_breach_flag = 0 THEN order_id END) / NULLIF(COUNT(DISTINCT order_id), 0), 2) as sla_compliance_rate,
    ROUND(AVG(delivery_days_actual), 2) as avg_delivery_days
FROM (
    SELECT DISTINCT
        se.seller_id,
        se.seller_city,
        se.seller_state,
        s.order_id,
        s.sla_breach_flag,
        s.delivery_days_actual
    FROM raw_sellers se
    JOIN raw_order_items oi ON se.seller_id = oi.seller_id
    JOIN sla_analysis s ON oi.order_id = s.order_id
) dedup
GROUP BY seller_id, seller_city, seller_state;

SELECT COUNT(*) FROM seller_performance;
SELECT * FROM seller_performance ORDER BY sla_compliance_rate DESC LIMIT 5;