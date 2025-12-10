#!/usr/bin/env python3
"""
Transform backend CAE data to strict OUTPUT SCHEMA
Follows RULES (STRICT — NEVER BREAK)
"""

import requests
from datetime import datetime, timedelta
from typing import Dict, Any, Optional
import json

# Standard km/year from Anexo III (exact values)
STANDARD_KM = {
    'M1': 13073,      # Turismo
    'N1': 15815,      # Furgoneta
    'N2': 53508,      # Camión
    'N3': 53508,      # Camión pesado
    'M3_URBANO': 46607,  # Autobús urbano
    'M3_AUTOCAR': 95000  # Autocar
}

# Lifetime years (V)
LIFETIME_YEARS = {
    'M1': 8,  # or 6
    'N1': 8,  # or 6
    'N2': 7,
    'N3': 7,
    'M3': 12
}

# CVA values (diesel consumption L/100km) by category
CVA_DIESEL = {
    'M1': 6.5,
    'N1': 8.0,
    'N2': 25.59,
    'N3': 30.0,
    'M3': 28.0
}

# CVN values (EV consumption kWh/100km)
CVN_EV = {
    'M1': 18,
    'N1': 25,
    'N2': 150,
    'N3': 180,
    'M3': 160
}

def get_categoria_from_tipo(tipo: str) -> str:
    """Infer DGT category from vehicle type"""
    tipo_lower = tipo.lower()
    if 'turismo' in tipo_lower or 'coche' in tipo_lower:
        return 'M1'
    elif 'furgon' in tipo_lower or 'van' in tipo_lower:
        return 'N1'
    elif 'camion' in tipo_lower or 'truck' in tipo_lower:
        return 'N2'  # Default to N2, could be N3
    elif 'autobus' in tipo_lower or 'bus' in tipo_lower:
        return 'M3'
    return 'N2'  # Default

def calculate_edad_anos(fecha_matriculacion: str) -> float:
    """Calculate vehicle age in years (decimal)"""
    try:
        fecha = datetime.strptime(fecha_matriculacion.split()[0], '%Y-%m-%d')
        today = datetime.now()
        edad_dias = (today - fecha).days
        return round(edad_dias / 365.25, 2)
    except:
        return 0.0

def is_tra050_eligible(fecha_matriculacion: str, arrendatario_desde: Optional[str]) -> tuple[bool, Optional[str]]:
    """Check TRA050 eligibility: > 1 year old, rental ≥ 14 months if renting"""
    try:
        fecha = datetime.strptime(fecha_matriculacion.split()[0], '%Y-%m-%d')
        today = datetime.now()
        edad_dias = (today - fecha).days
        
        # Must be > 1 year old (365 days)
        if edad_dias <= 365:
            return False, f"Vehículo tiene {edad_dias} días, requiere > 365 días"
        
        # If renting, must be ≥ 14 months (426 days)
        if arrendatario_desde:
            try:
                fecha_arrendamiento = datetime.strptime(arrendatario_desde.split()[0], '%Y-%m-%d')
                dias_arrendamiento = (today - fecha_arrendamiento).days
                if dias_arrendamiento < 426:
                    return False, f"Arrendamiento {dias_arrendamiento} días, requiere ≥ 426 días"
            except:
                pass
        
        return True, None
    except:
        return False, "Fecha de matriculación inválida"

def is_tra020_eligible(tiene_dos_itv: bool, ultima_km: Optional[int], penultima_km: Optional[int]) -> tuple[bool, Optional[str]]:
    """Check TRA020 eligibility: ≥2 favorable ITVs with increasing km"""
    if not tiene_dos_itv:
        return False, "Requiere ≥2 ITVs favorables"
    
    if ultima_km is None or penultima_km is None:
        return False, "No hay datos de km de ITVs"
    
    if ultima_km <= penultima_km:
        return False, "Los km no están aumentando entre ITVs"
    
    return True, None

def is_tra010_eligible(combustible: str) -> tuple[bool, Optional[str]]:
    """Check TRA010 eligibility: diesel only"""
    if combustible.lower() != 'diesel':
        return False, f"Solo diesel, este vehículo es {combustible}"
    return True, None

def calculate_tra050(categoria: str, edad_anos: float, eligible: bool) -> Dict[str, Any]:
    """Calculate TRA050 with strict formula"""
    km_estandar = STANDARD_KM.get(categoria, STANDARD_KM['N2'])
    vida_util = LIFETIME_YEARS.get(categoria, 7)
    cva = CVA_DIESEL.get(categoria, 25.59)
    cvn = CVN_EV.get(categoria, 150)
    
    if not eligible:
        return {
            "elegible": False,
            "motivo_no_elegible": "No cumple requisitos de edad o arrendamiento",
            "km_estandar_miteco": km_estandar,
            "vida_util_oficial": vida_util,
            "cva_diesel_l_100km": cva,
            "cvn_ev_kwh_100km": cvn,
            "cae_anual": 0,
            "cae_total_vida_util": 0,
            "valor_min": 0,
            "valor_max": 0,
            "valor_anual_min": 0,
            "valor_anual_max": 0,
            "co2_ahorrado_anual_kg": 0,
            "co2_ahorrado_total_kg": 0
        }
    
    # TRA050 formula: AE_TOTAL = L × f × (CVA − CVN) × V × 0.95 × 1.1
    # L = km_estandar, f = 10.5 kWh/L conversion, CVA-CVN in kWh
    L = km_estandar
    f = 10.5  # kWh per liter diesel equivalent
    cva_kwh = cva * f  # Convert L/100km to kWh/100km
    V = vida_util
    
    # CAE = (km/year × (CVA_kWh - CVN_kWh) / 100) × V × 0.95 × 1.1
    cae_anual = (L * (cva_kwh - cvn) / 100) * 0.95 * 1.1
    cae_total = cae_anual * V
    
    # € values: CAE × €58–€72
    valor_anual_min = int(cae_anual * 58)
    valor_anual_max = int(cae_anual * 72)
    valor_min = int(cae_total * 58)
    valor_max = int(cae_total * 72)
    
    # CO₂ saved: Use 2.68 kg CO₂/L diesel
    co2_per_liter = 2.68
    liters_saved_annual = (L * cva) / 100
    co2_ahorrado_anual = int(liters_saved_annual * co2_per_liter)
    co2_ahorrado_total = co2_ahorrado_anual * V
    
    return {
        "elegible": True,
        "motivo_no_elegible": None,
        "km_estandar_miteco": km_estandar,
        "vida_util_oficial": vida_util,
        "cva_diesel_l_100km": cva,
        "cvn_ev_kwh_100km": cvn,
        "cae_anual": int(cae_anual),
        "cae_total_vida_util": int(cae_total),
        "valor_min": valor_min,
        "valor_max": valor_max,
        "valor_anual_min": valor_anual_min,
        "valor_anual_max": valor_anual_max,
        "co2_ahorrado_anual_kg": co2_ahorrado_anual,
        "co2_ahorrado_total_kg": co2_ahorrado_total
    }

def calculate_tra020(km_real: Optional[int], eligible: bool) -> Dict[str, Any]:
    """Calculate TRA020: 7.5% saving on real km"""
    if not eligible or km_real is None:
        return {
            "elegible": False,
            "motivo_no_elegible": "No cumple requisitos de ITVs o no hay km reales",
            "cae_anual_estimado": 0,
            "valor_anual_min": 0,
            "valor_anual_max": 0
        }
    
    # TRA020 formula: AE_ANUAL = (real_km_year × 0.075 × 10.5) / 1000
    k = 0.075  # 7.5% saving
    f = 10.5   # kWh/L conversion
    cae_anual = (km_real * k * f) / 1000
    
    valor_anual_min = int(cae_anual * 58)
    valor_anual_max = int(cae_anual * 72)
    
    return {
        "elegible": True,
        "motivo_no_elegible": None,
        "cae_anual_estimado": int(cae_anual),
        "valor_anual_min": valor_anual_min,
        "valor_anual_max": valor_anual_max
    }

def calculate_tra010(km_real: Optional[int], km_estandar: int, eligible: bool) -> Dict[str, Any]:
    """Calculate TRA010: 4.5% saving on real or standard km"""
    if not eligible:
        return {
            "elegible": False,
            "motivo_no_elegible": "Solo vehículos diesel",
            "cae_anual_estimado": 0,
            "valor_anual_min": 0,
            "valor_anual_max": 0
        }
    
    # Use real km if available, otherwise standard
    km = km_real if km_real else km_estandar
    
    # TRA010 formula: AE_ANUAL = (km_year × 0.045 × 10.5) / 1000
    k = 0.045  # 4.5% saving
    f = 10.5   # kWh/L conversion
    cae_anual = (km * k * f) / 1000
    
    valor_anual_min = int(cae_anual * 58)
    valor_anual_max = int(cae_anual * 72)
    
    return {
        "elegible": True,
        "motivo_no_elegible": None,
        "cae_anual_estimado": int(cae_anual),
        "valor_anual_min": valor_anual_min,
        "valor_anual_max": valor_anual_max
    }

def transform_lead_to_schema(lead: Dict[str, Any]) -> Dict[str, Any]:
    """Transform backend lead to strict OUTPUT SCHEMA"""
    
    vehicle = lead.get('vehicle_data', {})
    
    # Extract basic fields
    matricula = vehicle.get('matricula', '')
    tipo_vehiculo = vehicle.get('tipo', '')
    fecha_matriculacion = vehicle.get('fecha_matriculacion', '').split()[0] if vehicle.get('fecha_matriculacion') else ''
    
    # Infer category
    categoria_dgt = get_categoria_from_tipo(tipo_vehiculo)
    
    # Calculate age
    edad_anos = calculate_edad_anos(vehicle.get('fecha_matriculacion', ''))
    
    # Mock data for fields not in current backend (would come from real data)
    titular = lead.get('name', 'N/A')
    arrendatario = None
    arrendatario_desde = None
    combustible = 'Diesel'  # Assume diesel for trucks
    euro_norma = None
    etiqueta_dgt = None
    km_real = None
    km_anualizado = None
    tiene_dos_itv = False
    ultima_itv_km = None
    penultima_itv_km = None
    dias_entre_itv = None
    
    # Check eligibility
    tra050_eligible, tra050_motivo = is_tra050_eligible(vehicle.get('fecha_matriculacion', ''), arrendatario_desde)
    tra020_eligible, tra020_motivo = is_tra020_eligible(tiene_dos_itv, ultima_itv_km, penultima_itv_km)
    tra010_eligible, tra010_motivo = is_tra010_eligible(combustible)
    
    # Calculate measures
    tra050 = calculate_tra050(categoria_dgt, edad_anos, tra050_eligible)
    tra020 = calculate_tra020(km_real, tra020_eligible)
    tra010 = calculate_tra010(km_real, tra050['km_estandar_miteco'], tra010_eligible)
    
    # Total potential
    total_min = tra050['valor_min'] + (tra010['valor_anual_min'] * tra050['vida_util_oficial'])
    total_max = tra050['valor_max'] + (tra010['valor_anual_max'] * tra050['vida_util_oficial'])
    
    # Recommendation
    if tra050_eligible:
        recomendacion = "TRA050 - Renovación completa recomendada (máximo valor)"
        estado = "ALTO POTENCIAL"
    elif tra020_eligible:
        recomendacion = "TRA020 - Telemática + eco-conducción"
        estado = "MEDIO"
    elif tra010_eligible:
        recomendacion = "TRA010 - Neumáticos alta eficiencia"
        estado = "BAJO"
    else:
        recomendacion = "No elegible para medidas CAE actuales"
        estado = "MUY BAJO"
    
    # Build strict schema
    return {
        "matricula": matricula,
        "tipo_vehiculo": tipo_vehiculo,
        "categoria_dgt": categoria_dgt,
        "marca_modelo": tipo_vehiculo,  # Use tipo as marca_modelo for now
        "fecha_matriculacion": fecha_matriculacion,
        "edad_anos": edad_anos,
        "titular": titular,
        "arrendatario": arrendatario,
        "arrendatario_desde": arrendatario_desde,
        "combustible": combustible,
        "euro_norma": euro_norma,
        "etiqueta_dgt": etiqueta_dgt,
        "km_real_ultimos_12_meses": km_real,
        "km_anualizado": km_anualizado,
        "tiene_dos_itv_validas": tiene_dos_itv,
        "ultima_itv_km": ultima_itv_km,
        "penultima_itv_km": penultima_itv_km,
        "dias_entre_itv": dias_entre_itv,
        "tra050": tra050,
        "tra020": tra020,
        "tra010": tra010,
        "total_potential": {
            "min": total_min,
            "max": total_max
        },
        "recomendacion_principal": recomendacion,
        "estado_general": estado,
        "fecha_analisis": datetime.now().isoformat()
    }

if __name__ == '__main__':
    # Fetch leads from backend
    response = requests.get('http://localhost:5061/api/leads/user/travisedwarddayton@gmail.com')
    data = response.json()
    
    if data.get('success') and data.get('leads'):
        transformed_leads = []
        for lead in data['leads']:
            try:
                transformed = transform_lead_to_schema(lead)
                transformed_leads.append(transformed)
            except Exception as e:
                print(f"Error transforming lead: {e}")
        
        # Output first transformed lead as example
        if transformed_leads:
            print(json.dumps(transformed_leads[0], indent=2, ensure_ascii=False))
            print(f"\n✅ Transformed {len(transformed_leads)} leads to strict schema")
    else:
        print("❌ No leads found")
