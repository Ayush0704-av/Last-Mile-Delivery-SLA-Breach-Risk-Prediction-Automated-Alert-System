import pandas as pd
from sqlalchemy import create_engine

engine = create_engine('mysql+pymysql://root:12345@localhost/olist_sla_db')

base_path = r"C:\Users\vayus\OneDrive\Desktop\placements\1. non tech\projects\project-2(Last-Mile Delivery)\data\raw data"

print("Loading orders...")
orders_df = pd.read_csv(f"{base_path}/olist_orders_dataset.csv")
orders_df.to_sql('raw_orders', con=engine, if_exists='append', index=False, chunksize=1000)
print(f"✅ Loaded {len(orders_df)} orders")
print("✅ DONE!")