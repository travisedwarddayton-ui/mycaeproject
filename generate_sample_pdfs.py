#!/usr/bin/env python3
"""
Generate 8 realistic sample ITV PDF reports for testing CAE eligibility.
5 eligible samples, 3 not eligible samples.
"""

from reportlab.lib.pagesizes import A4
from reportlab.lib.units import mm
from reportlab.pdfgen import canvas
from reportlab.lib import colors
from datetime import datetime, timedelta
import os

def create_itv_pdf(filename, data):
    """Create a realistic ITV PDF report"""
    c = canvas.Canvas(filename, pagesize=A4)
    width, height = A4
    
    # Header with station logo area
    c.setFont("Helvetica-Bold", 16)
    c.drawString(50, height - 50, data['station'])
    
    c.setFont("Helvetica", 10)
    c.drawString(50, height - 70, "INFORME DE INSPECCIÓN TÉCNICA DE VEHÍCULOS")
    c.drawString(50, height - 85, f"Estación ITV: {data['station_code']}")
    
    # Main data section
    y_position = height - 120
    
    # Vehicle identification
    c.setFont("Helvetica-Bold", 11)
    c.drawString(50, y_position, "IDENTIFICACIÓN DEL VEHÍCULO")
    y_position -= 20
    
    c.setFont("Helvetica", 10)
    fields = [
        ("Matrícula:", data['matricula']),
        ("Bastidor (VIN):", data['bastidor']),
        ("Marca:", data['marca']),
        ("Modelo:", data['modelo']),
        ("Tipo de vehículo:", data['tipo_vehiculo']),
    ]
    
    for label, value in fields:
        c.drawString(50, y_position, label)
        c.drawString(200, y_position, str(value))
        y_position -= 18
    
    y_position -= 10
    
    # Technical data
    c.setFont("Helvetica-Bold", 11)
    c.drawString(50, y_position, "DATOS TÉCNICOS")
    y_position -= 20
    
    c.setFont("Helvetica", 10)
    tech_fields = [
        ("Masa Máxima Autorizada (MMA):", f"{data['mma']} kg"),
        ("Tara:", f"{data['tara']} kg"),
        ("Número de plazas:", str(data['plazas'])),
    ]
    
    for label, value in tech_fields:
        c.drawString(50, y_position, label)
        c.drawString(250, y_position, value)
        y_position -= 18
    
    y_position -= 10
    
    # Inspection data
    c.setFont("Helvetica-Bold", 11)
    c.drawString(50, y_position, "DATOS DE LA INSPECCIÓN")
    y_position -= 20
    
    c.setFont("Helvetica", 10)
    insp_fields = [
        ("Fecha de inspección:", data['fecha_inspeccion']),
        ("Próxima ITV:", data['proxima_itv']),
        ("Tipo de inspección:", data['tipo_inspeccion']),
        ("Kilometraje:", f"{data['kilometraje']} km"),
    ]
    
    for label, value in insp_fields:
        c.drawString(50, y_position, label)
        c.drawString(200, y_position, value)
        y_position -= 18
    
    y_position -= 20
    
    # Result section (highlighted)
    c.setFont("Helvetica-Bold", 14)
    resultado_text = f"RESULTADO: {data['resultado']}"
    
    # Color code the result
    if data['resultado'] == 'FAVORABLE':
        c.setFillColor(colors.green)
    elif data['resultado'] == 'DESFAVORABLE':
        c.setFillColor(colors.orange)
    else:  # NEGATIVA
        c.setFillColor(colors.red)
    
    c.drawString(50, y_position, resultado_text)
    c.setFillColor(colors.black)
    y_position -= 30
    
    # Defects section (if any)
    if 'defectos' in data and data['defectos']:
        c.setFont("Helvetica-Bold", 11)
        c.drawString(50, y_position, "DEFECTOS OBSERVADOS:")
        y_position -= 18
        
        c.setFont("Helvetica", 9)
        for defecto in data['defectos']:
            c.drawString(70, y_position, f"• {defecto}")
            y_position -= 15
        
        y_position -= 10
    
    # Special regime note (if applicable)
    if data.get('servicio_publico'):
        c.setFont("Helvetica-Bold", 10)
        c.setFillColor(colors.blue)
        c.drawString(50, y_position, "VEHÍCULO DE SERVICIO PÚBLICO")
        c.setFillColor(colors.black)
        y_position -= 20
    
    # Footer
    c.setFont("Helvetica", 8)
    c.drawString(50, 50, f"Documento generado el {datetime.now().strftime('%d/%m/%Y %H:%M')}")
    c.drawString(50, 40, f"Estación ITV: {data['station']} - Código: {data['station_code']}")
    
    c.save()
    print(f"✅ Created: {filename}")

# Sample data for 8 ITV reports
# 5 ELIGIBLE samples
samples = [
    # 1. ELIGIBLE - Large truck, recent favorable ITV
    {
        'filename': 'itv_camion_eligible_1.pdf',
        'station': 'SGS ITV ESPAÑA',
        'station_code': 'M-001-SGS',
        'matricula': '7854 KLM',
        'bastidor': 'WDB9634321L234567',
        'marca': 'MERCEDES-BENZ',
        'modelo': 'ACTROS 2545',
        'tipo_vehiculo': 'CAMIÓN RÍGIDO',
        'mma': 25000,
        'tara': 9500,
        'plazas': 2,
        'fecha_inspeccion': (datetime.now() - timedelta(days=45)).strftime('%d/%m/%Y'),
        'proxima_itv': (datetime.now() + timedelta(days=320)).strftime('%d/%m/%Y'),
        'tipo_inspeccion': 'PERIÓDICA',
        'kilometraje': 385420,
        'resultado': 'FAVORABLE',
        'servicio_publico': False,
    },
    
    # 2. ELIGIBLE - Tractor unit, recent favorable ITV
    {
        'filename': 'itv_tractora_eligible_2.pdf',
        'station': 'APPLUS+ ITV',
        'station_code': 'B-034-APL',
        'matricula': '3421 FGH',
        'bastidor': 'XLRTE47MS0E234890',
        'marca': 'SCANIA',
        'modelo': 'R 450',
        'tipo_vehiculo': 'TRACTORA DE SEMI-REMOLQUE',
        'mma': 18500,
        'tara': 7200,
        'plazas': 2,
        'fecha_inspeccion': (datetime.now() - timedelta(days=120)).strftime('%d/%m/%Y'),
        'proxima_itv': (datetime.now() + timedelta(days=245)).strftime('%d/%m/%Y'),
        'tipo_inspeccion': 'PERIÓDICA',
        'kilometraje': 542100,
        'resultado': 'FAVORABLE',
        'servicio_publico': False,
    },
    
    # 3. ELIGIBLE - Bus, recent favorable ITV
    {
        'filename': 'itv_autobus_eligible_3.pdf',
        'station': 'ITEVELESA',
        'station_code': 'V-012-ITV',
        'matricula': '9012 BJK',
        'bastidor': 'VSA1234567890ABCD',
        'marca': 'IVECO',
        'modelo': 'CROSSWAY LE',
        'tipo_vehiculo': 'AUTOBÚS',
        'mma': 18000,
        'tara': 10500,
        'plazas': 55,
        'fecha_inspeccion': (datetime.now() - timedelta(days=90)).strftime('%d/%m/%Y'),
        'proxima_itv': (datetime.now() + timedelta(days=275)).strftime('%d/%m/%Y'),
        'tipo_inspeccion': 'PERIÓDICA',
        'kilometraje': 287650,
        'resultado': 'FAVORABLE',
        'servicio_publico': False,
    },
    
    # 4. ELIGIBLE - Heavy trailer, recent favorable ITV
    {
        'filename': 'itv_remolque_eligible_4.pdf',
        'station': 'PREVENCONTROL ITV',
        'station_code': 'SE-008-PVC',
        'matricula': 'R-5678-BBB',
        'bastidor': 'TRL123456789XYZ12',
        'marca': 'SCHWARZMÜLLER',
        'modelo': 'MEGA SPA 3E',
        'tipo_vehiculo': 'REMOLQUE CARGA',
        'mma': 24000,
        'tara': 6800,
        'plazas': 0,
        'fecha_inspeccion': (datetime.now() - timedelta(days=30)).strftime('%d/%m/%Y'),
        'proxima_itv': (datetime.now() + timedelta(days=335)).strftime('%d/%m/%Y'),
        'tipo_inspeccion': 'PERIÓDICA',
        'kilometraje': 0,  # Trailers don't have odometers
        'resultado': 'FAVORABLE',
        'servicio_publico': False,
    },
    
    # 5. ELIGIBLE - Taxi (special case: ≤3500 kg but eligible as taxi)
    {
        'filename': 'itv_taxi_eligible_5.pdf',
        'station': 'VEIASA ITV',
        'station_code': 'M-025-VEI',
        'matricula': '4567 MNP',
        'bastidor': 'VF1RY1B0H62345678',
        'marca': 'TOYOTA',
        'modelo': 'PRIUS HYBRID',
        'tipo_vehiculo': 'TURISMO (TAXI)',
        'mma': 1800,
        'tara': 1420,
        'plazas': 5,
        'fecha_inspeccion': (datetime.now() - timedelta(days=60)).strftime('%d/%m/%Y'),
        'proxima_itv': (datetime.now() + timedelta(days=305)).strftime('%d/%m/%Y'),
        'tipo_inspeccion': 'PERIÓDICA',
        'kilometraje': 198450,
        'resultado': 'FAVORABLE',
        'servicio_publico': True,  # TAXI = servicio público
    },
    
    # 6. NOT ELIGIBLE - Unfavorable result
    {
        'filename': 'itv_camion_no_eligible_1.pdf',
        'station': 'DEKRA ITV',
        'station_code': 'Z-015-DEK',
        'matricula': '6789 XYZ',
        'bastidor': 'WDB9634321L987654',
        'marca': 'MAN',
        'modelo': 'TGX 26.480',
        'tipo_vehiculo': 'CAMIÓN RÍGIDO',
        'mma': 26000,
        'tara': 9800,
        'plazas': 2,
        'fecha_inspeccion': (datetime.now() - timedelta(days=25)).strftime('%d/%m/%Y'),
        'proxima_itv': (datetime.now() + timedelta(days=60)).strftime('%d/%m/%Y'),  # Short validity
        'tipo_inspeccion': 'PERIÓDICA',
        'kilometraje': 612300,
        'resultado': 'DESFAVORABLE',
        'defectos': [
            'Defecto leve: Sistema de alumbrado - luz matrícula trasera',
            'Defecto grave: Sistema de frenado - eficacia insuficiente eje trasero',
        ],
        'servicio_publico': False,
    },
    
    # 7. NOT ELIGIBLE - ITV too old (more than 13 months)
    {
        'filename': 'itv_camion_no_eligible_2.pdf',
        'station': 'APPLUS+ ITV',
        'station_code': 'A-007-APL',
        'matricula': '2345 ABC',
        'bastidor': 'WJME2NTZ40C123456',
        'marca': 'DAF',
        'modelo': 'XF 105.460',
        'tipo_vehiculo': 'TRACTORA DE SEMI-REMOLQUE',
        'mma': 19000,
        'tara': 7500,
        'plazas': 2,
        'fecha_inspeccion': (datetime.now() - timedelta(days=450)).strftime('%d/%m/%Y'),  # 15 months ago
        'proxima_itv': (datetime.now() - timedelta(days=85)).strftime('%d/%m/%Y'),  # Already expired
        'tipo_inspeccion': 'PERIÓDICA',
        'kilometraje': 789200,
        'resultado': 'FAVORABLE',
        'servicio_publico': False,
    },
    
    # 8. NOT ELIGIBLE - Light vehicle (≤3500 kg) and not taxi/VTC
    {
        'filename': 'itv_furgoneta_no_eligible_3.pdf',
        'station': 'SGS ITV ESPAÑA',
        'station_code': 'M-018-SGS',
        'matricula': '8901 DEF',
        'bastidor': 'WF0NXXGBFN9W12345',
        'marca': 'FORD',
        'modelo': 'TRANSIT CUSTOM',
        'tipo_vehiculo': 'FURGONETA',
        'mma': 3200,
        'tara': 2050,
        'plazas': 3,
        'fecha_inspeccion': (datetime.now() - timedelta(days=75)).strftime('%d/%m/%Y'),
        'proxima_itv': (datetime.now() + timedelta(days=655)).strftime('%d/%m/%Y'),
        'tipo_inspeccion': 'PERIÓDICA',
        'kilometraje': 124500,
        'resultado': 'FAVORABLE',
        'servicio_publico': False,  # NOT a taxi/VTC, so not eligible
    },
]

# Generate all sample PDFs
output_dir = '/home/user/flutter_app/assets/samples'
os.makedirs(output_dir, exist_ok=True)

print("🔧 Generating 8 sample ITV PDF reports...\n")

for sample in samples:
    filepath = os.path.join(output_dir, sample['filename'])
    create_itv_pdf(filepath, sample)

print(f"\n✅ All 8 sample PDFs created in {output_dir}")
print("\n📊 Summary:")
print("   ✅ 5 ELIGIBLE samples (favorable ITV, MMA > 3500 kg or taxi)")
print("   ❌ 3 NOT ELIGIBLE samples (unfavorable result, expired ITV, light vehicle)")
