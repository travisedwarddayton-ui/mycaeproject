"""
Test TRA020 processor with sample data
"""
import sys
sys.path.insert(0, '/home/user/webapp/backend')

from models.tra020_models import TRA020Vehicle, Inspection, OwnershipPeriod, Baja
from services.tra020_processor import TRA020Processor


def create_test_vehicle_eligible():
    """Create a test vehicle that should be eligible"""
    return TRA020Vehicle(
        matricula="1234ABC",
        bastidor="VF1234567890123AB",
        marca="MERCEDES-BENZ",
        modelo="ACTROS",
        tipo_vehiculo="CAMION RIGIDO",
        masa_maxima_autorizada_kg=26000,
        titular_actual_nombre="TRANSPORTES SA",
        titular_actual_nif_cif="B12345678",
        es_renting=False,
        tipo_contrato=None,
        arrendador=None,
        arrendatario_actual=None,
        historial_arrendatarios=[],
        historial_titulares=[
            OwnershipPeriod(
                nombre="TRANSPORTES SA",
                fecha_inicio="2020-01-01",
                fecha_fin=None
            )
        ],
        bajas=[],
        historial_inspecciones=[
            Inspection(
                fecha="2025-11-15",
                fecha_caducidad="2026-11-15",
                estacion_itv="ITV MADRID",
                resultado="FAVORABLE",
                kilometros=125000,
                defectos=[]
            ),
            Inspection(
                fecha="2024-11-10",
                fecha_caducidad="2025-11-10",
                estacion_itv="ITV MADRID",
                resultado="FAVORABLE",
                kilometros=100000,
                defectos=[]
            ),
            Inspection(
                fecha="2023-11-05",
                fecha_caducidad="2024-11-05",
                estacion_itv="ITV MADRID",
                resultado="FAVORABLE",
                kilometros=75000,
                defectos=[]
            )
        ],
        fecha_matriculacion="2018-03-15",
        combustible="Diesel"
    )


def create_test_vehicle_renting_eligible():
    """Create a test vehicle in renting that meets 14-month requirement"""
    return TRA020Vehicle(
        matricula="5678DEF",
        bastidor="VF5678901234567CD",
        marca="IVECO",
        modelo="DAILY",
        tipo_vehiculo="FURGONETA",
        masa_maxima_autorizada_kg=3500,
        titular_actual_nombre="RENTING SA",
        titular_actual_nif_cif="B99999999",
        es_renting=True,
        tipo_contrato="Renting",
        arrendador="RENTING SA",
        arrendatario_actual="CLIENTE SL",
        historial_arrendatarios=[
            OwnershipPeriod(
                nombre="CLIENTE SL",
                fecha_inicio="2023-01-01",
                fecha_fin=None  # Current, 24+ months
            )
        ],
        historial_titulares=[],
        bajas=[],
        historial_inspecciones=[
            Inspection(
                fecha="2025-10-20",
                fecha_caducidad="2026-10-20",
                estacion_itv="ITV BARCELONA",
                resultado="FAVORABLE",
                kilometros=80000,
                defectos=[]
            ),
            Inspection(
                fecha="2024-10-15",
                fecha_caducidad="2025-10-15",
                estacion_itv="ITV BARCELONA",
                resultado="FAVORABLE",
                kilometros=60000,
                defectos=[]
            )
        ],
        fecha_matriculacion="2021-06-10",
        combustible="Diesel"
    )


def create_test_vehicle_not_eligible():
    """Create a test vehicle that is NOT eligible (not owned by client)"""
    return TRA020Vehicle(
        matricula="9999XYZ",
        bastidor="VF9999999999999ZZ",
        marca="RENAULT",
        modelo="MASTER",
        tipo_vehiculo="FURGONETA",
        masa_maxima_autorizada_kg=3500,
        titular_actual_nombre="OTRA EMPRESA SL",
        titular_actual_nif_cif="B88888888",
        es_renting=False,
        tipo_contrato=None,
        arrendador=None,
        arrendatario_actual=None,
        historial_arrendatarios=[],
        historial_titulares=[],
        bajas=[],
        historial_inspecciones=[
            Inspection(
                fecha="2025-09-01",
                fecha_caducidad="2026-09-01",
                estacion_itv="ITV VALENCIA",
                resultado="FAVORABLE",
                kilometros=50000,
                defectos=[]
            ),
            Inspection(
                fecha="2024-09-01",
                fecha_caducidad="2025-09-01",
                estacion_itv="ITV VALENCIA",
                resultado="FAVORABLE",
                kilometros=30000,
                defectos=[]
            )
        ],
        fecha_matriculacion="2022-01-15",
        combustible="Diesel"
    )


def main():
    """Run tests"""
    print("=" * 80)
    print("TRA020 PROCESSOR TEST")
    print("=" * 80)
    
    # Initialize processor with client list
    client_list = ["B12345678", "TRANSPORTES SA", "CLIENTE SL"]
    processor = TRA020Processor(client_list)
    
    print(f"\n✅ Processor initialized with {len(client_list)} clients:")
    for client in client_list:
        print(f"   - {client}")
    
    # Test 1: Eligible vehicle (owned by client)
    print("\n" + "=" * 80)
    print("TEST 1: ELIGIBLE VEHICLE (Owned by client)")
    print("=" * 80)
    vehicle1 = create_test_vehicle_eligible()
    result1 = processor.process_vehicle(vehicle1)
    
    print("\n📊 RESULT:")
    print(f"   Matrícula: {result1.matricula}")
    print(f"   Eligible: {result1.comentarios == ''}")
    print(f"   Fecha penúltima: {result1.fecha_penultima}")
    print(f"   Lectura penúltima: {result1.lectura_penultima:,} km")
    print(f"   Fecha última: {result1.fecha_ultima}")
    print(f"   Lectura última: {result1.lectura_ultima:,} km")
    print(f"   Días entre: {result1.dias_entre}")
    print(f"   km ITVs: {result1.km_itvs:,}")
    print(f"   km 1 año: {result1.km_1_anio:,.2f}")
    print(f"   km nac: {result1.km_nac:,.2f}")
    print(f"   Comentarios: {result1.comentarios or '(ninguno)'}")
    
    # Test 2: Eligible renting vehicle
    print("\n" + "=" * 80)
    print("TEST 2: ELIGIBLE RENTING VEHICLE (Meets 14-month requirement)")
    print("=" * 80)
    vehicle2 = create_test_vehicle_renting_eligible()
    result2 = processor.process_vehicle(vehicle2)
    
    print("\n📊 RESULT:")
    print(f"   Matrícula: {result2.matricula}")
    print(f"   Eligible: {result2.comentarios == ''}")
    print(f"   km 1 año: {result2.km_1_anio:,.2f}")
    print(f"   km nac: {result2.km_nac:,.2f}")
    print(f"   Comentarios: {result2.comentarios or '(ninguno)'}")
    
    # Test 3: NOT eligible vehicle
    print("\n" + "=" * 80)
    print("TEST 3: NOT ELIGIBLE VEHICLE (Not owned by client)")
    print("=" * 80)
    vehicle3 = create_test_vehicle_not_eligible()
    result3 = processor.process_vehicle(vehicle3)
    
    print("\n📊 RESULT:")
    print(f"   Matrícula: {result3.matricula}")
    print(f"   Eligible: {result3.comentarios == ''}")
    print(f"   Comentarios: {result3.comentarios}")
    
    # Summary
    print("\n" + "=" * 80)
    print("TEST SUMMARY")
    print("=" * 80)
    print(f"✅ Test 1 (Owned): {'PASS' if result1.comentarios == '' else 'FAIL'}")
    print(f"✅ Test 2 (Renting): {'PASS' if result2.comentarios == '' else 'FAIL'}")
    print(f"✅ Test 3 (Not eligible): {'PASS' if result3.comentarios != '' else 'FAIL'}")
    
    # Verify calculations for Test 1
    expected_km_itvs = 125000 - 100000
    expected_dias = 370  # Approx Nov 10, 2024 to Nov 15, 2025
    expected_km_1_anio = (expected_km_itvs / expected_dias) * 365
    
    print(f"\n📐 CALCULATION VERIFICATION (Test 1):")
    print(f"   Expected km ITVs: {expected_km_itvs:,}")
    print(f"   Actual km ITVs: {result1.km_itvs:,}")
    print(f"   Match: {result1.km_itvs == expected_km_itvs}")
    
    print(f"\n   Expected días (approx): ~{expected_dias}")
    print(f"   Actual días: {result1.dias_entre}")
    
    print(f"\n   Expected km 1 año (approx): {expected_km_1_anio:,.2f}")
    print(f"   Actual km 1 año: {result1.km_1_anio:,.2f}")
    
    print("\n✅ All tests completed!")


if __name__ == "__main__":
    main()
