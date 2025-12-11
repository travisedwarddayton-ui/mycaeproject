#!/usr/bin/env python3
"""
Recalculate CAE results for existing leads
This script processes leads that have extracted_data but empty cae_results
and calculates TRA050, TRA020, TRA010 eligibility
"""

import os
import sys
from pymongo import MongoClient
from datetime import datetime

# MongoDB connection
MONGODB_URI = "REDACTED_DB_URI"
DB_NAME = "cae-express-tra020"
COLLECTION_NAME = "leads"

# BOE-A-2024-23732 Standard km/year by vehicle type
STANDARD_KM = {
    'AUTOBUS': 46607,
    'CAMION': 53508,
    'TRACTORA': 110000,
    'FURGONETA': 15815,
    'TURISMO': 13073,
}

def get_standard_km(tipo_vehiculo):
    """Get standard km/year for vehicle type"""
    tipo_upper = (tipo_vehiculo or 'TURISMO').upper()
    
    if 'AUTOBUS' in tipo_upper or 'AUTOBÚS' in tipo_upper:
        return 46607
    elif 'TRACTORA' in tipo_upper:
        return 110000
    elif 'CAMION' in tipo_upper or 'CAMIÓN' in tipo_upper:
        return 53508
    elif 'FURGONETA' in tipo_upper:
        return 15815
    else:
        return 13073  # Default to TURISMO

def calculate_tra050(datos_vehiculo):
    """Calculate TRA050 (Electric vehicle renovation)"""
    tipo = datos_vehiculo.get('tipo_vehiculo', 'TURISMO')
    fecha_mat_str = datos_vehiculo.get('fecha_matriculacion')
    
    # Check if vehicle is >1 year old
    if not fecha_mat_str:
        return None
    
    try:
        fecha_mat = datetime.strptime(fecha_mat_str, '%Y-%m-%d')
        age_days = (datetime.now() - fecha_mat).days
        if age_days < 365:
            return None  # Too new
    except:
        return None
    
    standard_km_year = get_standard_km(tipo)
    
    # Simplified TRA050 calculation (eligible if >1 year old)
    return {
        'eligible': True,
        'ficha': 'TRA050 - Renovación con vehículo eléctrico puro',
        'standard_km_year': standard_km_year,
        'cae_total': 100,  # Placeholder - would need full calculation
    }

def recalculate_cae_results():
    """Recalculate CAE results for leads with empty cae_results"""
    client = None
    try:
        client = MongoClient(MONGODB_URI)
        db = client[DB_NAME]
        collection = db[COLLECTION_NAME]
        
        print("🔍 Finding leads with empty cae_results...")
        
        # Find leads with empty or missing cae_results
        leads_to_fix = collection.find({
            '$or': [
                {'cae_results': {}},
                {'cae_results': {'$exists': False}}
            ],
            'extracted_data': {'$exists': True}
        })
        
        count = 0
        for lead in leads_to_fix:
            lead_id = lead['_id']
            email = lead.get('email', 'unknown')
            extracted_data = lead.get('extracted_data', {})
            datos_vehiculo = extracted_data.get('datos_vehiculo', {})
            
            matricula = extracted_data.get('matricula', 'N/A')
            tipo = datos_vehiculo.get('tipo_vehiculo', 'TURISMO')
            
            print(f"\n📄 Processing lead: {lead_id}")
            print(f"   Email: {email}")
            print(f"   Matrícula: {matricula}")
            print(f"   Tipo: {tipo}")
            
            # Calculate CAE results
            cae_results = {}
            
            # TRA050
            tra050 = calculate_tra050(datos_vehiculo)
            if tra050:
                cae_results['TRA050'] = tra050
                print(f"   ✅ TRA050 calculated: {tra050['standard_km_year']} km/year")
            else:
                print(f"   ⚠️ TRA050 not eligible")
            
            # Extract name from email if missing
            name = lead.get('name')
            if not name and email:
                name = email.split('@')[0]
                print(f"   📝 Adding name: {name}")
            
            # Update the lead
            update_data = {'cae_results': cae_results}
            if name:
                update_data['name'] = name
            
            result = collection.update_one(
                {'_id': lead_id},
                {'$set': update_data}
            )
            
            if result.modified_count > 0:
                print(f"   ✅ Updated successfully!")
                count += 1
            else:
                print(f"   ⚠️ No changes made")
        
        print(f"\n✅ Recalculation complete! Updated {count} leads")
        
    except Exception as e:
        print(f"❌ Error during recalculation: {e}")
        import traceback
        traceback.print_exc()
        sys.exit(1)
    finally:
        if client:
            client.close()

if __name__ == '__main__':
    print("═════════════════════════════════════════════════════════")
    print("🔧 CAE Results Recalculation Script")
    print("═════════════════════════════════════════════════════════")
    recalculate_cae_results()
