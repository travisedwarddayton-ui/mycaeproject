#!/usr/bin/env python3
"""
Delete all records from test email domains (@test.com, @example.com) in MongoDB
"""

from pymongo import MongoClient
import os

# MongoDB connection (using the same URI as backend API)
MONGO_URI = os.getenv('MONGODB_URI', 'REDACTED_DB_URI')
MONGODB_DB = os.getenv('MONGODB_DB', 'cae-express-tra020')

print(f"🔗 Connecting to MongoDB...")
client = MongoClient(MONGO_URI)
db = client[MONGODB_DB]
leads_collection = db['leads']
print(f"✅ Connected to database: {MONGODB_DB}")

print("🔍 Searching for test email records...")

# Find all records with test email domains
test_domains = ["@test\\.com$", "@example\\.com$"]
query = {"email": {"$regex": "|".join(test_domains)}}

test_records = list(leads_collection.find(
    query,
    {"_id": 1, "email": 1, "vehicle_data.matricula": 1}
))

print(f"📊 Found {len(test_records)} records with test email domains")

if len(test_records) == 0:
    print("✅ No test records to delete")
    exit(0)

# Show what will be deleted
print("\n🗑️  Records to be deleted:")
for i, record in enumerate(test_records[:10], 1):
    email = record.get('email', 'N/A')
    matricula = record.get('vehicle_data', {}).get('matricula', 'N/A') if 'vehicle_data' in record else 'N/A'
    print(f"  {i}. {email} - {matricula}")

if len(test_records) > 10:
    print(f"  ... and {len(test_records) - 10} more")

# Confirm deletion
print(f"\n⚠️  About to delete {len(test_records)} records!")
confirm = input("Type 'DELETE' to confirm: ")

if confirm != 'DELETE':
    print("❌ Deletion cancelled")
    exit(0)

# Delete records
print("\n🗑️  Deleting records...")
result = leads_collection.delete_many(query)

print(f"\n✅ Deleted {result.deleted_count} records successfully!")

# Verify deletion
remaining = leads_collection.count_documents(query)
print(f"📊 Remaining test email records: {remaining}")

# Show total records after deletion
total_after = leads_collection.count_documents({})
print(f"📊 Total records in database: {total_after}")
