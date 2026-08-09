import google.generativeai as genai
import mysql.connector
import json

conn = mysql.connector.connect(
    host="localhost",
    user="root",
    password="12345",
    database="olist_sla_db"
)

cursor = conn.cursor(dictionary=True)

query = """
SELECT 
    p.order_id,
    p.risk_probability,
    p.risk_level,
    p.primary_risk_factor,
    s.delivery_days_actual,
    s.delivery_days_expected
FROM risk_predictions p
JOIN sla_analysis s ON p.order_id = s.order_id
WHERE p.risk_level IN ('Critical', 'High')
LIMIT 5;
"""

cursor.execute(query)
high_risk_orders = cursor.fetchall()

print("\n" + "="*80)
print("🤖 GOOGLE GEMINI - ALERT SUMMARY GENERATION")
print("="*80 + "\n")

orders_text = json.dumps(high_risk_orders, default=str, indent=2)

genai.configure(api_key="AQ.Ab8RN6Kks0Hcjau5JeX1pNVfvq6XqhvNJsMg2M5diHh-7xwphQ")

model = genai.GenerativeModel('gemini-3.1-flash-lite')

prompt = f"""Analyze these high-risk delivery orders. Generate alert summary.

HIGH-RISK ORDERS:
{orders_text}

Provide:
1. Risk Overview
2. Top 3 Actions
3. Escalation Path"""

try:
    response = model.generate_content(prompt)
    
    print("📋 AI-GENERATED ALERT SUMMARY:\n")
    print(response.text)
    print("\n✅ Alert generated successfully!")
    
except Exception as e:
    print(f"❌ Error: {e}")

cursor.close()
conn.close()

print("\n" + "="*80 + "\n")