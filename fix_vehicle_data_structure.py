#!/usr/bin/env python3
"""
Fix vehicle data structure in MongoDB
Migrate 'extracted_data' to 'vehicle_data' format for dashboard compatibility
"""

import os
import sys
from pymongo import MongoClient

# MongoDB connection
MONGODB_URI = "REDACTED_DB_URI"
DB_NAME = "cae-express-tra020"
COLLECTION_NAME = "leads"

def migrate_vehicle_data():
    """Migrate extracted_data to vehicle_data format"""
    client = None
    try:
        client = MongoClient(MONGODB_URI)
        db = client[DB_NAME]
        collection = db[COLLECTION_NAME]
        
        print("🔍 Finding leads with extracted_data but no vehicle_data...")
        
        # Find all leads that have extracted_data but no vehicle_data
        leads_to_fix = collection.find({
            'extracted_data': {'$exists': True},
            'vehicle_data': {'$exists': False}
        })
        
        count = 0
        for lead in leads_to_fix:
            lead_id = lead['_id']
            email = lead.get('email', 'unknown')
            extracted_data = lead.get('extracted_data', {})
            
            print(f"\n📄 Processing lead: {lead_id}")
            print(f"   Email: {email}")
            print(f"   Matricula: {extracted_data.get('matricula', 'N/A')}")
            
            # Transform extracted_data to vehicle_data format
            datos_vehiculo = extracted_data.get('datos_vehiculo', {})
            
            vehicle_data = {
                'matricula': extracted_data.get('matricula'),
                'tipo': datos_vehiculo.get('tipo_vehiculo'),
                'fecha_matriculacion': datos_vehiculo.get('fecha_matriculacion'),
                # Add more fields if needed
                'marca': datos_vehiculo.get('marca'),
                'modelo': datos_vehiculo.get('modelo'),
                'bastidor': extracted_data.get('bastidor'),
            }
            
            # Update the lead
            result = collection.update_one(
                {'_id': lead_id},
                {'$set': {'vehicle_data': vehicle_data}}
            )
            
            if result.modified_count > 0:
                print(f"   ✅ Updated successfully!")
                count += 1
            else:
                print(f"   ⚠️ No changes made")
        
        print(f"\n✅ Migration complete! Updated {count} leads")
        
    except Exception as e:
        print(f"❌ Error during migration: {e}")
        sys.exit(1)
    finally:
        if client:
            client.close()

if __name__ == '__main__':
    print("═════════════════════════════════════════════════════════")
    print("🔧 Vehicle Data Structure Migration Script")
    print("═════════════════════════════════════════════════════════")
    migrate_vehicle_data()
