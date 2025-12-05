#!/usr/bin/env python3
"""
Generate 10 realistic Spanish ITV PDF samples for CAE Express TRA020
5 eligible + 5 non-eligible scenarios
"""
from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas
from reportlab.lib.units import mm
from datetime import datetime, timedelta
import os

# Output directory
output_dir = "/home/user/flutter_app_tra020/assets/samples"
os.makedirs(output_dir, exist_ok=True)

def create_itv_pdf(filename, data):
    """Create realistic ITV PDF with complete inspection history"""
    pdf_path = os.path.join(output_dir, filename)
    c = canvas.Canvas(pdf_path, pagesize=A4)
    width, height = A4
    
    # Header
    c.setFont("Helvetica-Bold", 16)
    c.drawString(50, height - 50, "INFORME DE INSPECCIÓN TÉCNICA DE VEHÍCULOS")
    c.setFont("Helvetica", 10)
    c.drawString(50, height - 70, f"Estación ITV: {data['estacion']}")
    c.drawString(50, height - 85, f"Fecha de emisión: {datetime.now().strftime('%d/%m/%Y')}")
    
    # Vehicle identification section
    y = height - 120
    c.setFont("Helvetica-Bold", 12)
    c.drawString(50, y, "IDENTIFICACIÓN DEL VEHÍCULO")
    
    y -= 25
    c.setFont("Helvetica", 10)
    c.drawString(50, y, f"Matrícula: {data['matricula']}")
    y -= 15
    c.drawString(50, y, f"Bastidor: {data['bastidor']}")
    y -= 15
    c.drawString(50, y, f"Marca: {data['marca']}")
    c.drawString(250, y, f"Modelo: {data['modelo']}")
    y -= 15
    c.drawString(50, y, f"F. de matriculación: {data['fecha_matriculacion']}")
    c.drawString(250, y, f"F. de 1ª matriculación: {data['fecha_primera_matriculacion']}")
    
    # Owner information
    y -= 30
    c.setFont("Helvetica-Bold", 12)
    c.drawString(50, y, "DATOS DEL TITULAR")
    
    y -= 25
    c.setFont("Helvetica", 10)
    c.drawString(50, y, f"Filiación: {data['titular']}")
    y -= 15
    c.drawString(50, y, f"CIF/NIF: {data['cif']}")
    
    # Renting information (if applicable)
    if data.get('renting'):
        y -= 15
        c.drawString(50, y, f"Renting: {data['renting']}")
        if data.get('arrendatario'):
            y -= 15
            c.drawString(50, y, f"Arrendatario: {data['arrendatario']}")
            y -= 15
            c.drawString(50, y, f"Periodo arrendamiento: {data['periodo_arrendamiento']}")
    else:
        y -= 15
        c.drawString(50, y, "Renting: No")
    
    # Registration history (if applicable)
    if data.get('historial_titulares'):
        y -= 30
        c.setFont("Helvetica-Bold", 12)
        c.drawString(50, y, "HISTORIAL DE TITULARES")
        y -= 20
        c.setFont("Helvetica", 10)
        for hist in data['historial_titulares']:
            c.drawString(50, y, f"{hist['fecha']}: {hist['titular']}")
            y -= 15
    
    # Bajas (deregistration) section
    if data.get('bajas'):
        y -= 20
        c.setFont("Helvetica-Bold", 12)
        c.drawString(50, y, "HISTÓRICO DE BAJAS")
        y -= 20
        c.setFont("Helvetica", 10)
        for baja in data['bajas']:
            c.drawString(50, y, f"Baja desde: {baja['desde']} hasta: {baja['hasta']}")
            y -= 15
    
    # Inspection history
    y -= 30
    c.setFont("Helvetica-Bold", 12)
    c.drawString(50, y, "HISTORIAL DE INSPECCIONES")
    
    y -= 25
    c.setFont("Helvetica-Bold", 9)
    c.drawString(50, y, "Fecha")
    c.drawString(120, y, "Lectura km")
    c.drawString(200, y, "Resultado")
    c.drawString(300, y, "Estación")
    
    y -= 3
    c.line(50, y, width - 50, y)
    y -= 12
    
    c.setFont("Helvetica", 9)
    for insp in data['inspecciones']:
        c.drawString(50, y, insp['fecha'])
        c.drawString(120, y, f"{insp['km']:,}".replace(',', '.'))
        c.drawString(200, y, insp['resultado'])
        c.drawString(300, y, insp['estacion'])
        y -= 15
        
        # Add new page if running out of space
        if y < 100:
            c.showPage()
            y = height - 50
            c.setFont("Helvetica", 9)
    
    # Technical data section
    y -= 20
    c.setFont("Helvetica-Bold", 12)
    c.drawString(50, y, "CARACTERÍSTICAS TÉCNICAS")
    
    y -= 25
    c.setFont("Helvetica", 10)
    c.drawString(50, y, f"Tipo de vehículo: {data['tipo_vehiculo']}")
    y -= 15
    c.drawString(50, y, f"Masa Máxima Autorizada (MMA): {data['mma']} kg")
    y -= 15
    c.drawString(50, y, f"Tara: {data.get('tara', 'N/A')} kg")
    
    # Footer
    c.setFont("Helvetica", 8)
    c.drawString(50, 30, "Este documento tiene carácter informativo y no sustituye a la tarjeta de ITV oficial")
    c.drawString(50, 20, f"Generado automáticamente - {datetime.now().strftime('%d/%m/%Y %H:%M:%S')}")
    
    c.save()
    print(f"✅ Created: {filename}")
    return pdf_path

# Sample 1: ELIGIBLE - Clean vehicle, client owner, two favorable ITVs
create_itv_pdf("tra020_sample_01_eligible.pdf", {
    'estacion': 'ITV Applus+ Madrid',
    'matricula': '0128KGB',
    'bastidor': 'WDB9634321L456789',
    'marca': 'MERCEDES-BENZ',
    'modelo': 'ACTROS 2548',
    'fecha_matriculacion': '15/03/2020',
    'fecha_primera_matriculacion': '15/03/2020',
    'titular': 'TRANSPORTES GONZÁLEZ SL',
    'cif': 'B12345678',
    'renting': None,
    'inspecciones': [
        {'fecha': '02/12/2024', 'km': 615070, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Madrid'},
        {'fecha': '11/12/2023', 'km': 573881, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Madrid'},
        {'fecha': '18/11/2022', 'km': 531245, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Madrid'},
        {'fecha': '20/12/2021', 'km': 488920, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Madrid'},
    ],
    'tipo_vehiculo': 'CAMIÓN RÍGIDO',
    'mma': '26000',
    'tara': '9500'
})

# Sample 2: ELIGIBLE - Renting >= 14 months with client as arrendatario
create_itv_pdf("tra020_sample_02_eligible_renting.pdf", {
    'estacion': 'ITV SGS Tarragona',
    'matricula': '4567BCD',
    'bastidor': 'VSSZZZ4KZCR234567',
    'marca': 'SCANIA',
    'modelo': 'R 450',
    'fecha_matriculacion': '10/06/2019',
    'fecha_primera_matriculacion': '10/06/2019',
    'titular': 'RENTING TRUCKS SA',
    'cif': 'A99887766',
    'renting': 'Sí',
    'arrendatario': 'LOGÍSTICA MADRID SA',
    'periodo_arrendamiento': 'Desde 01/09/2023 hasta 31/12/2025 (28 meses)',
    'inspecciones': [
        {'fecha': '15/11/2024', 'km': 782340, 'resultado': 'FAVORABLE', 'estacion': 'SGS Tarragona'},
        {'fecha': '20/10/2023', 'km': 723100, 'resultado': 'FAVORABLE', 'estacion': 'SGS Tarragona'},
        {'fecha': '12/09/2022', 'km': 661850, 'resultado': 'FAVORABLE', 'estacion': 'SGS Tarragona'},
    ],
    'tipo_vehiculo': 'TRACTORA',
    'mma': '44000',
    'tara': '8200'
})

# Sample 3: ELIGIBLE - Historial de titulares with client >= 14 months
create_itv_pdf("tra020_sample_03_eligible_historial.pdf", {
    'estacion': 'ITV Itevelesa Sevilla',
    'matricula': '7890XYZ',
    'bastidor': 'WDB96342131234567',
    'marca': 'IVECO',
    'modelo': 'STRALIS 420',
    'fecha_matriculacion': '22/08/2018',
    'fecha_primera_matriculacion': '22/08/2018',
    'titular': 'AUTOCARES CASTILLA SL',
    'cif': 'B98765432',
    'renting': None,
    'historial_titulares': [
        {'fecha': '15/03/2023', 'titular': 'AUTOCARES CASTILLA SL (B98765432)'},
        {'fecha': '10/01/2018', 'titular': 'PROPIETARIO ANTERIOR SA'},
    ],
    'inspecciones': [
        {'fecha': '08/10/2024', 'km': 895220, 'resultado': 'FAVORABLE', 'estacion': 'Itevelesa Sevilla'},
        {'fecha': '12/09/2023', 'km': 838500, 'resultado': 'FAVORABLE', 'estacion': 'Itevelesa Sevilla'},
        {'fecha': '05/08/2022', 'km': 779100, 'resultado': 'FAVORABLE', 'estacion': 'Itevelesa Sevilla'},
    ],
    'tipo_vehiculo': 'AUTOCAR',
    'mma': '19000',
    'tara': '11200'
})

# Sample 4: ELIGIBLE - Client with post-2023 ownership (partial savings)
create_itv_pdf("tra020_sample_04_eligible_post2023.pdf", {
    'estacion': 'ITV Dekra Valencia',
    'matricula': '1234FGH',
    'bastidor': 'VF3YBYHYKFS123456',
    'marca': 'RENAULT',
    'modelo': 'T HIGH 520',
    'fecha_matriculacion': '05/04/2021',
    'fecha_primera_matriculacion': '05/04/2021',
    'titular': 'DISTRIBUCIONES RÁPIDAS SL',
    'cif': 'B11223344',
    'renting': None,
    'historial_titulares': [
        {'fecha': '15/06/2023', 'titular': 'DISTRIBUCIONES RÁPIDAS SL (B11223344)'},
        {'fecha': '05/04/2021', 'titular': 'FLOTA GENERAL SA'},
    ],
    'inspecciones': [
        {'fecha': '20/11/2024', 'km': 456780, 'resultado': 'FAVORABLE', 'estacion': 'Dekra Valencia'},
        {'fecha': '25/10/2023', 'km': 398450, 'resultado': 'FAVORABLE', 'estacion': 'Dekra Valencia'},
        {'fecha': '18/09/2022', 'km': 342100, 'resultado': 'FAVORABLE', 'estacion': 'Dekra Valencia'},
    ],
    'tipo_vehiculo': 'CAMIÓN RÍGIDO',
    'mma': '18000',
    'tara': '7800'
})

# Sample 5: ELIGIBLE - Clean case with three favorable ITVs
create_itv_pdf("tra020_sample_05_eligible_clean.pdf", {
    'estacion': 'ITV Applus+ Barcelona',
    'matricula': '5678MNP',
    'bastidor': 'WMAH17ZZZ5W123456',
    'marca': 'MAN',
    'modelo': 'TGX 18.640',
    'fecha_matriculacion': '12/02/2019',
    'fecha_primera_matriculacion': '12/02/2019',
    'titular': 'FLOTA NACIONAL SA',
    'cif': 'A55667788',
    'renting': None,
    'inspecciones': [
        {'fecha': '05/12/2024', 'km': 1023450, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Barcelona'},
        {'fecha': '10/11/2023', 'km': 958300, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Barcelona'},
        {'fecha': '15/10/2022', 'km': 891650, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Barcelona'},
        {'fecha': '20/09/2021', 'km': 823100, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Barcelona'},
    ],
    'tipo_vehiculo': 'TRACTORA',
    'mma': '40000',
    'tara': '7500'
})

# Sample 6: NOT ELIGIBLE - Renting < 14 months
create_itv_pdf("tra020_sample_06_not_eligible_renting_short.pdf", {
    'estacion': 'ITV SGS Madrid',
    'matricula': '9012QRS',
    'bastidor': 'WDB9634321L789012',
    'marca': 'MERCEDES-BENZ',
    'modelo': 'AXOR 1843',
    'fecha_matriculacion': '08/09/2020',
    'fecha_primera_matriculacion': '08/09/2020',
    'titular': 'LEASYS RENT SA',
    'cif': 'A11223344',
    'renting': 'Sí',
    'arrendatario': 'EMPRESA EXTERNA SL',
    'periodo_arrendamiento': 'Desde 01/06/2024 hasta 31/12/2024 (7 meses)',
    'inspecciones': [
        {'fecha': '10/10/2024', 'km': 412300, 'resultado': 'FAVORABLE', 'estacion': 'SGS Madrid'},
        {'fecha': '15/09/2023', 'km': 358900, 'resultado': 'FAVORABLE', 'estacion': 'SGS Madrid'},
        {'fecha': '20/08/2022', 'km': 301500, 'resultado': 'FAVORABLE', 'estacion': 'SGS Madrid'},
    ],
    'tipo_vehiculo': 'CAMIÓN RÍGIDO',
    'mma': '18000',
    'tara': '6800'
})

# Sample 7: NOT ELIGIBLE - Baja after 01/01/2023
create_itv_pdf("tra020_sample_07_not_eligible_baja.pdf", {
    'estacion': 'ITV Applus+ Zaragoza',
    'matricula': '3456TUV',
    'bastidor': 'VSSZZZ4KZCR345678',
    'marca': 'VOLVO',
    'modelo': 'FH16 750',
    'fecha_matriculacion': '25/11/2017',
    'fecha_primera_matriculacion': '25/11/2017',
    'titular': 'TRANSPORTES GONZÁLEZ SL',
    'cif': 'B12345678',
    'renting': None,
    'bajas': [
        {'desde': '15/03/2024', 'hasta': '10/09/2024'}
    ],
    'inspecciones': [
        {'fecha': '20/11/2024', 'km': 1156700, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Zaragoza'},
        {'fecha': '05/10/2023', 'km': 1098500, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Zaragoza'},
        {'fecha': '12/09/2022', 'km': 1035200, 'resultado': 'FAVORABLE', 'estacion': 'Applus+ Zaragoza'},
    ],
    'tipo_vehiculo': 'TRACTORA',
    'mma': '44000',
    'tara': '9100'
})

# Sample 8: NOT ELIGIBLE - No two favorable ITVs (one DESFAVORABLE)
create_itv_pdf("tra020_sample_08_not_eligible_desfavorable.pdf", {
    'estacion': 'ITV Dekra Bilbao',
    'matricula': '9857KPH',
    'bastidor': 'ZCFC270D505208650',
    'marca': 'UNVI',
    'modelo': 'COMPA/70C18',
    'fecha_matriculacion': '17/09/2018',
    'fecha_primera_matriculacion': '17/09/2018',
    'titular': 'AUTOS CARBALLO SLU',
    'cif': 'B15478965',
    'renting': None,
    'inspecciones': [
        {'fecha': '15/11/2024', 'km': 567890, 'resultado': 'DESFAVORABLE', 'estacion': 'Dekra Bilbao'},
        {'fecha': '10/10/2023', 'km': 523100, 'resultado': 'FAVORABLE', 'estacion': 'Dekra Bilbao'},
        {'fecha': '05/09/2022', 'km': 478450, 'resultado': 'FAVORABLE', 'estacion': 'Dekra Bilbao'},
    ],
    'tipo_vehiculo': 'AUTOCAR',
    'mma': '18000',
    'tara': '10500'
})

# Sample 9: NOT ELIGIBLE - Odometer rollback
create_itv_pdf("tra020_sample_09_not_eligible_rollback.pdf", {
    'estacion': 'ITV SGS Valencia',
    'matricula': '6789WXY',
    'bastidor': 'WDB96342131567890',
    'marca': 'DAF',
    'modelo': 'XF 480',
    'fecha_matriculacion': '30/05/2019',
    'fecha_primera_matriculacion': '30/05/2019',
    'titular': 'LOGÍSTICA MADRID SA',
    'cif': 'A87654321',
    'renting': None,
    'inspecciones': [
        {'fecha': '25/11/2024', 'km': 456200, 'resultado': 'FAVORABLE', 'estacion': 'SGS Valencia'},
        {'fecha': '30/10/2023', 'km': 598300, 'resultado': 'FAVORABLE', 'estacion': 'SGS Valencia'},
        {'fecha': '15/09/2022', 'km': 523100, 'resultado': 'FAVORABLE', 'estacion': 'SGS Valencia'},
    ],
    'tipo_vehiculo': 'TRACTORA',
    'mma': '40000',
    'tara': '7800'
})

# Sample 10: NOT ELIGIBLE - Not client owner and no valid renting
create_itv_pdf("tra020_sample_10_not_eligible_no_client.pdf", {
    'estacion': 'ITV Itevelesa Madrid',
    'matricula': '2345ZAB',
    'bastidor': 'VF3YBYHYKFS234567',
    'marca': 'RENAULT',
    'modelo': 'D WIDE 320',
    'fecha_matriculacion': '18/07/2020',
    'fecha_primera_matriculacion': '18/07/2020',
    'titular': 'EMPRESA NO CLIENTE SA',
    'cif': 'A99999999',
    'renting': None,
    'inspecciones': [
        {'fecha': '05/12/2024', 'km': 389500, 'resultado': 'FAVORABLE', 'estacion': 'Itevelesa Madrid'},
        {'fecha': '10/11/2023', 'km': 341200, 'resultado': 'FAVORABLE', 'estacion': 'Itevelesa Madrid'},
        {'fecha': '15/10/2022', 'km': 295800, 'resultado': 'FAVORABLE', 'estacion': 'Itevelesa Madrid'},
    ],
    'tipo_vehiculo': 'CAMIÓN RÍGIDO',
    'mma': '16000',
    'tara': '6200'
})

print("\n" + "="*60)
print("✅ Successfully created 10 TRA020 sample ITV PDFs!")
print("="*60)
print("\n📊 Sample distribution:")
print("  ✅ Eligible (5):")
print("     1. tra020_sample_01_eligible.pdf - Clean client owner")
print("     2. tra020_sample_02_eligible_renting.pdf - Renting >= 14 months")
print("     3. tra020_sample_03_eligible_historial.pdf - Historial titulares >= 14 months")
print("     4. tra020_sample_04_eligible_post2023.pdf - Post-2023 ownership")
print("     5. tra020_sample_05_eligible_clean.pdf - Clean with 4 ITVs")
print("\n  ❌ Not Eligible (5):")
print("     6. tra020_sample_06_not_eligible_renting_short.pdf - Renting < 14 months")
print("     7. tra020_sample_07_not_eligible_baja.pdf - Baja after 01/01/2023")
print("     8. tra020_sample_08_not_eligible_desfavorable.pdf - DESFAVORABLE result")
print("     9. tra020_sample_09_not_eligible_rollback.pdf - Odometer rollback")
print("     10. tra020_sample_10_not_eligible_no_client.pdf - Not client owner")
print("\n📁 Location: /home/user/flutter_app_tra020/assets/samples/")
