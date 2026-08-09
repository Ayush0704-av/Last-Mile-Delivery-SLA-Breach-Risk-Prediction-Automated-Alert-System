USE olist_sla_db;

INSERT INTO risk_predictions (
    order_id,
    order_value,
    freight_value,
    days_to_delivery,
    seller_city,
    customer_city,
    risk_probability,
    risk_level,
    primary_risk_factor,
    model_version
)
SELECT 
    s.order_id,
    COALESCE(SUM(oi.price), 0) as order_value,
    COALESCE(SUM(oi.freight_value), 0) as freight_value,
    s.delivery_days_expected as days_to_delivery,
    se.seller_city,
    c.customer_city,
    ROUND(
        CASE 
            WHEN s.sla_breach_flag = 1 THEN 0.85  -- Already late = high risk
            WHEN s.delivery_days_actual >= s.delivery_days_expected THEN 0.65  -- Close to deadline
            WHEN s.delivery_days_expected > 10 THEN 0.45  -- Long delivery = medium risk
            ELSE 0.25  -- Short delivery = low risk
        END, 4
    ) as risk_probability,
    CASE 
        WHEN s.sla_breach_flag = 1 THEN 'Critical'
        WHEN s.delivery_days_actual >= s.delivery_days_expected THEN 'High'
        WHEN s.delivery_days_expected > 10 THEN 'Medium'
        ELSE 'Low'
    END as risk_level,
    CASE 
        WHEN s.sla_breach_flag = 1 THEN 'Already Breached'
        WHEN s.delivery_days_actual >= s.delivery_days_expected THEN 'Near Deadline'
        WHEN s.delivery_days_expected > 10 THEN 'Long Distance'
        ELSE 'Standard'
    END as primary_risk_factor,
    'v1.0' as model_version
FROM sla_analysis s
LEFT JOIN raw_order_items oi ON s.order_id = oi.order_id
LEFT JOIN raw_sellers se ON oi.seller_id = se.seller_id
LEFT JOIN raw_customers c ON s.customer_id = c.customer_id
WHERE s.order_id NOT IN (SELECT order_id FROM risk_predictions WHERE order_id IS NOT NULL)
GROUP BY s.order_id, s.sla_breach_flag, s.delivery_days_actual, s.delivery_days_expected, 
         s.order_status, se.seller_city, c.customer_city;
         
SELECT 
  risk_level,
  COUNT(*) as count,
  ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM risk_predictions), 2) as percentage,
  ROUND(AVG(risk_probability), 4) as avg_risk_score
FROM risk_predictions
GROUP BY risk_level
ORDER BY risk_level DESC;