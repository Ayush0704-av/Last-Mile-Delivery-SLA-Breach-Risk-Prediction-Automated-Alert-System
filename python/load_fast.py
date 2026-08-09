import pandas as pd
from sqlalchemy import create_engine

engine = create_engine('mysql+pymysql://root:12345@localhost/olist_sla_db')

base_path = r"C:\Users\vayus\OneDrive\Desktop\placements\1. non tech\projects\project-2(Last-Mile Delivery)\data\raw data"

print("Loading customers...")
customers_df = pd.read_csv(f"{base_path}/olist_customers_dataset.csv")
customers_df.to_sql('raw_customers', con=engine, if_exists='append', index=False, chunksize=1000)
print(f"✅ Loaded {len(customers_df)} customers")

print("Loading sellers...")
sellers_df = pd.read_csv(f"{base_path}/olist_sellers_dataset.csv")
sellers_df.to_sql('raw_sellers', con=engine, if_exists='append', index=False, chunksize=1000)
print(f"✅ Loaded {len(sellers_df)} sellers")

print("Loading order items...")
items_df = pd.read_csv(f"{base_path}/olist_order_items_dataset.csv")
items_df.to_sql('raw_order_items', con=engine, if_exists='append', index=False, chunksize=1000)
print(f"✅ Loaded {len(items_df)} items")

print("✅✅✅ ALL DATA LOADED SUCCESSFULLY! ✅✅✅")

