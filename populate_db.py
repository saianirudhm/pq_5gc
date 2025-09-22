import csv
from pymongo import MongoClient

# MongoDB connection
mongo_host = "mongodb://10.162.149.200:27017"
client = MongoClient(mongo_host)
db = client["open5gs"]
collection = db["ue"]

print(collection.count_documents({}))  # test connection

csv_file = "./ueransim/ue_list.csv"

with open(csv_file, newline='') as f:
    reader = csv.DictReader(f)
    for row in reader:
        subscriber_doc = {
            "imsi": row["imsi"],
            "security": {
                "k": row["k"],
                "opc": row["opc"],
                "amf": "8000"
            },
            "slice": [{"sst": 1, "default_indicator": True}]
        }
        collection.insert_one(subscriber_doc)

print("Inserted UEs from CSV into MongoDB successfully!")
