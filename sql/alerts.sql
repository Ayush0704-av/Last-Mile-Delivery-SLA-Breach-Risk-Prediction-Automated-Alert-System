USE olist_sla_db;

INSERT INTO alerts_log (
    order_id,
    alert_type,
    severity_level,
    risk_level,
    alert_message,
    recommended_action,
    status
)
SELECT 
    p.order_id,
    'SLA_BREACH_RISK' as alert_type,
    CASE WHEN p.risk_level = 'Critical' THEN 'Critical' ELSE 'Warning' END as severity_level,
    p.risk_level,
    CONCAT('Order ', p.order_id, ' has ', ROUND(p.risk_probability * 100, 1), '% breach risk. Factor: ', p.primary_risk_factor) as alert_message,
    CASE 
        WHEN p.risk_level = 'Critical' THEN 'Escalate to supervisor immediately'
        WHEN p.risk_level = 'High' THEN 'Monitor closely & prepare contingency'
        ELSE 'Standard monitoring'
    END as recommended_action,
    'Open' as status
FROM risk_predictions p
WHERE p.risk_level IN ('Critical', 'High')
    AND p.order_id NOT IN (SELECT order_id FROM alerts_log WHERE alert_type = 'SLA_BREACH_RISK');
    
SELECT 
  severity_level,
  COUNT(*) as alert_count,
  status
FROM alerts_log
GROUP BY severity_level, status;