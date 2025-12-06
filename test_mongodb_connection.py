#!/usr/bin/env python3
"""
Test MongoDB connection to Firestore
"""
import sys

try:
    from pymongo import MongoClient
    from pymongo.errors import ConnectionFailure, OperationFailure
    from datetime import datetime
    print("✅ pymongo imported successfully\n")
except ImportError as e:
    print(f"❌ pymongo not installed: {e}")
    print("\n📦 Installing pymongo...")
    import subprocess
    subprocess.check_call([sys.executable, "-m", "pip", "install", "pymongo"])
    from pymongo import MongoClient
    from pymongo.errors import ConnectionFailure, OperationFailure
    from datetime import datetime
    print("✅ pymongo installed and imported\n")

# MongoDB connection string for Firestore
MONGO_URI = "REDACTED_DB_URI"

def test_connection():
    print("🔥 Testing MongoDB Connection to Firestore...\n")
    
    try:
        # Connect to MongoDB/Firestore
        print("📡 Connecting to Firestore via MongoDB protocol...")
        client = MongoClient(MONGO_URI, serverSelectionTimeoutMS=10000)
        
        # Test connection
        print("🔍 Testing server connection...")
        client.admin.command('ping')
        print("✅ Successfully connected to Firestore!\n")
        
        # Get database
        db = client['cae-express-tra020']
        print(f"📊 Database: {db.name}")
        
        # List collections
        print("\n📚 Collections in database:")
        collections = db.list_collection_names()
        if collections:
            for i, coll in enumerate(collections, 1):
                print(f"  {i}. {coll}")
        else:
            print("  (No collections yet)")
        
        # Check if 'leads' collection exists
        print("\n🔍 Checking 'leads' collection...")
        if 'leads' in collections:
            leads_collection = db['leads']
            count = leads_collection.count_documents({})
            print(f"✅ 'leads' collection exists with {count} documents")
            
            # Show sample documents
            if count > 0:
                print("\n📄 Sample documents:")
                for i, doc in enumerate(leads_collection.find().limit(3), 1):
                    print(f"\n  Document {i}:")
                    print(f"    ID: {doc.get('_id')}")
                    print(f"    Name: {doc.get('name')}")
                    print(f"    Email: {doc.get('email')}")
                    print(f"    Created: {doc.get('created_at')}")
        else:
            print("⚠️  'leads' collection doesn't exist yet (will be created on first write)")
        
        # Try to insert a test document
        print("\n\n📝 Testing document insertion...")
        test_lead = {
            'name': 'Test User (MongoDB)',
            'email': 'test_mongodb@example.com',
            'phone': '+34 600 000 001',
            'company': 'MongoDB Test Company',
            'auth_method': 'mongodb_test',
            'vehicle_data': {
                'matricula': 'TEST456',
                'tipo_vehiculo': 'FURGONETA',
                'fecha_matriculacion': '01/01/2023',
            },
            'cae_results': {
                'TRA050': {
                    'eligible': True,
                    'cae_anual': 234,
                    'eur_anual_min': 13548,
                    'eur_anual_max': 16818,
                }
            },
            'created_at': datetime.now().isoformat(),
            'gdpr_consent': True,
            'status': 'mongodb_test',
            'source': 'mongodb_connection_test',
        }
        
        leads_collection = db['leads']
        result = leads_collection.insert_one(test_lead)
        print(f"✅ Test document inserted successfully!")
        print(f"📄 Document ID: {result.inserted_id}\n")
        
        # Read it back
        print("📥 Reading document back...")
        doc = leads_collection.find_one({'_id': result.inserted_id})
        if doc:
            print("✅ Document retrieved successfully!")
            print(f"   Name: {doc.get('name')}")
            print(f"   Email: {doc.get('email')}")
            print(f"   Phone: {doc.get('phone')}")
            print(f"   GDPR Consent: {doc.get('gdpr_consent')}")
        
        print("\n\n🎉 SUCCESS! MongoDB/Firestore connection is working!")
        print("✅ Your Flutter app can now save user registrations!")
        print("✅ No security rules configuration needed via console!")
        
        return True
        
    except ConnectionFailure as e:
        print(f"❌ CONNECTION FAILED: {e}")
        print("\n⚠️  Possible issues:")
        print("  1. Network connectivity")
        print("  2. Firewall blocking connection")
        print("  3. Invalid credentials")
        return False
        
    except OperationFailure as e:
        print(f"❌ OPERATION FAILED: {e}")
        print("\n⚠️  Possible issues:")
        print("  1. Authentication failed")
        print("  2. Permission denied")
        print("  3. Database configuration issue")
        return False
        
    except Exception as e:
        print(f"❌ UNEXPECTED ERROR: {e}")
        print(f"\nError type: {type(e).__name__}")
        return False
    
    finally:
        try:
            client.close()
            print("\n🔌 Connection closed")
        except:
            pass

if __name__ == '__main__':
    success = test_connection()
    sys.exit(0 if success else 1)
