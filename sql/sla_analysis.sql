USE olist_sla_db;

INSERT INTO sla_analysis (
    order_id,
    customer_id,
    order_status,
    order_purchase_timestamp,
    order_estimated_delivery_date,
    order_delivered_customer_date,
    delivery_days_actual,
    delivery_days_expected,
    sla_breach_flag,
    days_late
)
SELECT 
    ro.order_id,
    ro.customer_id,
    ro.order_status,
    ro.order_purchase_timestamp,
    DATE(ro.order_estimated_delivery_date) as order_estimated_delivery_date,
    DATE(ro.order_delivered_customer_date) as order_delivered_customer_date,
    DATEDIFF(DATE(ro.order_delivered_customer_date), DATE(ro.order_purchase_timestamp)) as delivery_days_actual,
    DATEDIFF(DATE(ro.order_estimated_delivery_date), DATE(ro.order_purchase_timestamp)) as delivery_days_expected,
    CASE WHEN DATE(ro.order_delivered_customer_date) > DATE(ro.order_estimated_delivery_date) THEN 1 ELSE 0 END as sla_breach_flag,
    CASE WHEN DATE(ro.order_delivered_customer_date) > DATE(ro.order_estimated_delivery_date) 
        THEN DATEDIFF(DATE(ro.order_delivered_customer_date), DATE(ro.order_estimated_delivery_date)) 
        ELSE 0 
    END as days_late
FROM raw_orders ro
WHERE ro.order_delivered_customer_date IS NOT NULL;

SELECT COUNT(*) FROM sla_analysis;

SELECT 
  sla_breach_flag,
  COUNT(*) as count,
  ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM sla_analysis), 2) as percentage
FROM sla_analysis
GROUP BY sla_breach_flag;