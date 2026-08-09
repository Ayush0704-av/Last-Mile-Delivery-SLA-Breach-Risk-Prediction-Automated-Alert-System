import mysql.connector
import pandas as pd

# Connect to MySQL
conn = mysql.connector.connect(
    host="localhost",
    user="root",
    password="12345",
    database="olist_sla_db"
)

cursor = conn.cursor(dictionary=True)

# Fetch high-risk orders
query = """
SELECT 
    p.order_id,
    p.risk_probability,
    p.risk_level,
    p.primary_risk_factor,
    s.delivery_days_actual,
    s.delivery_days_expected,
    c.customer_city,
    se.seller_city
FROM risk_predictions p
JOIN sla_analysis s ON p.order_id = s.order_id
LEFT JOIN raw_customers c ON s.customer_id = c.customer_id
LEFT JOIN raw_order_items oi ON p.order_id = oi.order_id
LEFT JOIN raw_sellers se ON oi.seller_id = se.seller_id
WHERE p.risk_level IN ('Critical', 'High')
LIMIT 10;
"""

cursor.execute(query)
results = cursor.fetchall()

print("\n" + "="*80)
print("🚨 HIGH-RISK ORDERS - TOP 10")
print("="*80)

for order in results:
    print(f"\n📦 Order ID: {order['order_id']}")
    print(f"   Risk Level: {order['risk_level']} ({order['risk_probability']*100:.1f}%)")
    print(f"   Risk Factor: {order['primary_risk_factor']}")
    print(f"   Delivery: {order['delivery_days_actual']} days (expected {order['delivery_days_expected']})")
    if order['customer_city']:
        print(f"   Route: {order['seller_city']} → {order['customer_city']}")

cursor.close()
conn.close()

print("\n" + "="*80 + "\n")