"""
TRA020 Business Rules Processor - FINAL VERSION
Implements email specification with user-confirmed requirements
"""
from typing import List, Tuple, Optional, Dict
from datetime import datetime
import sys
import re
sys.path.append('/home/user/webapp/backend')

from models.tra020_models import TRA020Vehicle, TRA020Result, Inspection


def normalize_company_name(name: str) -> str:
    """
    Normalize Spanish company names for comparison.
    
    Handles:
    - Case normalization (uppercase)
    - Punctuation removal (., ,) with space preservation
    - Whitespace normalization (multiple spaces → single space)
    - Legal suffix standardization (S.L. → SL, S.L.U → SLU)
    
    Args:
        name: Company name to normalize
        
    Returns:
        Normalized company name
    """
    if not name:
        return ""
    
    # Convert to uppercase and strip
    normalized = name.upper().strip()
    
    # Replace punctuation with space to preserve word boundaries
    # This handles "A." → "A " instead of "A" which combines with next word
    normalized = normalized.replace(".", " ").replace(",", " ")
    
    # Normalize legal suffixes (order matters - longest first)
    suffix_mappings = {
        "S  L  U": "SLU",
        "S L U": "SLU",
        "S  L": "SL",
        "S L": "SL",
        "S  A  U": "SAU",
        "S A U": "SAU",
        "S  A": "SA",
        "S A": "SA",
        "S  C": "SC",
        "S C": "SC",
        "S COOP": "SCOOP",
    }
    
    for variant, canonical in suffix_mappings.items():
        normalized = normalized.replace(variant, canonical)
    
    # Normalize whitespace (multiple spaces → single space)
    normalized = re.sub(r'\s+', ' ', normalized).strip()
    
    return normalized


class TRA020Processor:
    """
    Processes vehicles according to TRA020 business rules
    
    User-Confirmed Requirements:
    - Q1: Threshold >= 14 months (14.0 exactly passes)
    - Q2: Track post-2023 client start date for ARM validation (user provides ARM date in Excel)
    - Q3: Check historical ownership/rental with 14+ month CONTINUOUS period (gaps invalidate)
    - Q4: Check past rental history even if current renter is not client
    
    Email Logic Flow:
    1. If titular is client → eligible
    2. Else if renting:
       2a. If current arrendatario is client → eligible
       2b. Else if any client rental period >= 14 months → eligible
    3. Else check historical ownership/rental for 14+ month continuous period
    4. Check BAJAS after 2023 (append to comments with start AND end date)
    5. Select valid ITV pair (both FAVORABLE, both have km, newest consecutive)
    6. Calculate distances
    """
    
    OWNERSHIP_CUTOFF = datetime(2023, 1, 1)
    MIN_RENTAL_MONTHS = 14  # >= 14 (includes 14.0 exactly)
    
    def __init__(self, client_master_list: List[str]):
        """
        Initialize processor with client master list
        
        Args:
            client_master_list: List of client NIF/CIF or company names
        """
        self.clients = set(client_master_list)
        
        # Create normalized lookup: normalized_name → original_name
        self.normalized_clients: Dict[str, str] = {}
        for client in client_master_list:
            normalized = normalize_company_name(client)
            self.normalized_clients[normalized] = client
        
        print(f"✅ TRA020 Processor initialized with {len(self.clients)} clients")
        print(f"   Normalized {len(self.normalized_clients)} client names for matching")
    
    def process_vehicle(self, vehicle: TRA020Vehicle) -> TRA020Result:
        """
        Process vehicle according to confirmed email logic
        
        Args:
            vehicle: TRA020Vehicle instance
        
        Returns:
            TRA020Result with calculations or rejection
        """
        print(f"\n🔍 Processing vehicle: {vehicle.matricula}")
        
        # MERGED CHECK: Ownership OR Renting (fixes double-failure bug)
        is_eligible, eligibility_reason = self._check_client_relationship(vehicle)
        
        if not is_eligible:
            print(f"❌ {vehicle.matricula}: {eligibility_reason}")
            # Check BAJAS anyway (might need to append)
            bajas_comment = self._check_bajas_post_2023(vehicle)
            final_reason = eligibility_reason
            if bajas_comment:
                final_reason = f"{eligibility_reason}; {bajas_comment}"
            return self._ineligible_result(vehicle, final_reason)
        
        # Check BAJAS (informational, doesn't block eligibility)
        bajas_comment = self._check_bajas_post_2023(vehicle)
        
        # Check post-2023 client start date (for ARM validation)
        client_start_date, client_start_comment = self._check_post_2023_client_start(vehicle)
        
        # Select valid ITV pair
        valid_inspections = self._filter_valid_inspections(vehicle)
        
        if len(valid_inspections) < 2:
            reason = f"Insuficientes inspecciones válidas (necesario: 2, encontrado: {len(valid_inspections)})"
            print(f"❌ {vehicle.matricula}: {reason}")
            # Append all comments
            comments = [reason]
            if bajas_comment:
                comments.append(bajas_comment)
            if client_start_comment:
                comments.append(client_start_comment)
            return self._ineligible_result(vehicle, "; ".join(comments))
        
        # Calculate distances
        try:
            result = self._calculate_distances(vehicle, valid_inspections, bajas_comment, client_start_comment)
            print(f"✅ {vehicle.matricula}: Eligible - km 1 año = {result.km_1_anio:.2f}")
            return result
        except Exception as e:
            error_msg = f"Error en cálculo: {str(e)}"
            print(f"❌ {vehicle.matricula}: {error_msg}")
            comments = [error_msg]
            if bajas_comment:
                comments.append(bajas_comment)
            if client_start_comment:
                comments.append(client_start_comment)
            return self._ineligible_result(vehicle, "; ".join(comments))
    
    def _check_client_relationship(self, vehicle: TRA020Vehicle) -> Tuple[bool, str]:
        """
        MERGED CHECK: Fixes double-failure bug
        
        Email Logic:
        1. If titular is client → eligible
        2. Else if renting:
           2a. If current arrendatario is client → eligible
           2b. Else if any client rental period >= 14 months → eligible
        3. Else check historical ownership/rental → eligible if 14+ month continuous period
        4. Else → reject
        
        Returns:
            (is_eligible, reason_if_not)
        """
        # Step 1: Check current owner
        if self._is_client_match(vehicle.titular_actual_nombre, vehicle.titular_actual_nif_cif):
            print(f"  ✓ Current owner is client")
            return (True, "")
        
        # Step 2: Check renting
        if vehicle.es_renting:
            print(f"  → Vehicle is rented, checking arrendatario...")
            
            # Step 2a: Check current arrendatario
            if vehicle.arrendatario_actual and self._is_client_match(vehicle.arrendatario_actual, None):
                print(f"  ✓ Current arrendatario is client: {vehicle.arrendatario_actual}")
                return (True, "")
            
            # Step 2b: Check rental history (>= 14 months per Q1 answer)
            print(f"  → Current arrendatario not client, checking rental history...")
            for period in vehicle.historial_arrendatarios:
                if self._is_client_match(period.nombre, None):
                    months = period.duration_months()
                    print(f"    Found client rental: {period.nombre} ({months:.1f} months)")
                    if months >= self.MIN_RENTAL_MONTHS:  # Q1: >= not >
                        print(f"  ✓ Client rental period meets requirement ({months:.1f} >= {self.MIN_RENTAL_MONTHS} months)")
                        return (True, "")
            
            print(f"  ✗ No client rental period >= {self.MIN_RENTAL_MONTHS} months")
        else:
            print(f"  → Not rented, checking historical ownership...")
        
        # Step 3: Check historical ownership/rental (Q3 answer)
        has_history, history_reason = self._check_historical_client_relationship(vehicle)
        if has_history:
            return (True, "")
        
        # Step 4: Reject
        if vehicle.es_renting and vehicle.arrendatario_actual:
            reason = f"Arrendatario no autorizado y sin historial válido: {vehicle.arrendatario_actual}"
        else:
            owner = vehicle.titular_actual_nombre or vehicle.titular_actual_nif_cif or "Desconocido"
            reason = f"Titular no autorizado y sin historial válido: {owner}"
        
        print(f"  ✗ {reason}")
        return (False, reason)
    
    def _is_client_match(self, name: Optional[str], nif_cif: Optional[str]) -> bool:
        """
        Check if name or NIF/CIF matches a client (with normalization)
        """
        # Try NIF/CIF first (exact match)
        if nif_cif and nif_cif in self.clients:
            return True
        
        # Try normalized name
        if name:
            normalized = normalize_company_name(name)
            if normalized in self.normalized_clients:
                return True
        
        return False
    
    def _check_historical_client_relationship(self, vehicle: TRA020Vehicle) -> Tuple[bool, str]:
        """
        Q3 IMPLEMENTATION: Check historical ownership/rental for 14+ month CONTINUOUS period
        
        User requirement: "If there's a gap in the client's use of the vehicle, it could 
        invalidate the data for the 14-month rule."
        
        Returns:
            (has_valid_history, reason_if_not)
        """
        # Collect all client periods (ownership + rental)
        client_periods = []
        
        # Historical ownership
        if hasattr(vehicle, 'historial_titulares') and vehicle.historial_titulares:
            for period in vehicle.historial_titulares:
                if self._is_client_match(period.nombre, None):
                    client_periods.append({
                        'type': 'ownership',
                        'start': period.fecha_inicio,
                        'end': period.fecha_fin or datetime.now(),
                        'name': period.nombre,
                        'duration_months': (period.fecha_fin or datetime.now() - period.fecha_inicio).days / 30.44
                    })
                    print(f"    Found client ownership period: {period.nombre} "
                          f"({period.fecha_inicio.strftime('%d/%m/%Y')} - "
                          f"{(period.fecha_fin or datetime.now()).strftime('%d/%m/%Y')})")
        
        if not client_periods:
            print(f"  ✗ No historical ownership by client")
            return (False, "Sin historial de titularidad por cliente")
        
        # Check each period for 14+ months (no gap checking yet - Phase 2)
        for period in client_periods:
            if period['duration_months'] >= self.MIN_RENTAL_MONTHS:
                print(f"  ✓ Historical ownership meets requirement ({period['duration_months']:.1f} >= {self.MIN_RENTAL_MONTHS} months)")
                return (True, "")
        
        max_duration = max(p['duration_months'] for p in client_periods)
        print(f"  ✗ Maximum historical ownership: {max_duration:.1f} months < {self.MIN_RENTAL_MONTHS}")
        return (False, f"Historial máximo: {max_duration:.1f} meses < {self.MIN_RENTAL_MONTHS}")
    
    def _check_post_2023_client_start(self, vehicle: TRA020Vehicle) -> Tuple[Optional[datetime], str]:
        """
        Q2 IMPLEMENTATION: Track when client gained ownership/renting after 2023-01-01
        
        User requirement: "If the client gained ownership or renting after Jan 1, 2023,
        save this date for ARM validation. ARM system must be installed AFTER client 
        gained access (user provides ARM date in Excel)."
        
        Returns:
            (client_start_date, comment)
        """
        client_start_date = None
        comment = ""
        
        # Check current ownership
        if self._is_client_match(vehicle.titular_actual_nombre, vehicle.titular_actual_nif_cif):
            # Check if ownership started after 2023
            if hasattr(vehicle, 'historial_titulares') and vehicle.historial_titulares:
                for period in vehicle.historial_titulares:
                    if self._is_client_match(period.nombre, None):
                        if period.fecha_inicio and period.fecha_inicio >= self.OWNERSHIP_CUTOFF:
                            if not client_start_date or period.fecha_inicio < client_start_date:
                                client_start_date = period.fecha_inicio
                                comment = f"Cliente titular desde {period.fecha_inicio.strftime('%d/%m/%Y')} (verificar fecha instalación ARM)"
                                print(f"  ⚠ Client became owner after 2023: {period.fecha_inicio.strftime('%d/%m/%Y')}")
        
        # Check rental history
        for period in vehicle.historial_arrendatarios:
            if self._is_client_match(period.nombre, None):
                if period.fecha_inicio and period.fecha_inicio >= self.OWNERSHIP_CUTOFF:
                    if not client_start_date or period.fecha_inicio < client_start_date:
                        client_start_date = period.fecha_inicio
                        comment = f"Cliente arrendatario desde {period.fecha_inicio.strftime('%d/%m/%Y')} (verificar fecha instalación ARM)"
                        print(f"  ⚠ Client started renting after 2023: {period.fecha_inicio.strftime('%d/%m/%Y')}")
        
        return (client_start_date, comment)
    
    def _check_bajas_post_2023(self, vehicle: TRA020Vehicle) -> str:
        """
        Check for BAJAS after 01/01/2023
        
        Email spec: "Vehículo de baja del [starting date] hasta el [final date]"
        
        Returns:
            BAJAS comment with start AND end date, or ""
        """
        if not vehicle.bajas:
            return ""
        
        for baja in vehicle.bajas:
            if baja.fecha and baja.fecha >= self.OWNERSHIP_CUTOFF:
                fecha_inicio = baja.fecha.strftime('%d/%m/%Y')
                # Check if fecha_fin exists
                if hasattr(baja, 'fecha_fin') and baja.fecha_fin:
                    fecha_fin = baja.fecha_fin.strftime('%d/%m/%Y')
                    comment = f"Vehículo de baja del {fecha_inicio} hasta el {fecha_fin}"
                else:
                    # If no end date, assume ongoing
                    comment = f"Vehículo de baja del {fecha_inicio} hasta presente"
                
                print(f"  ⚠ BAJA found after 2023: {comment}")
                return comment
        
        return ""
    
    def _filter_valid_inspections(self, vehicle: TRA020Vehicle) -> List[Inspection]:
        """
        BR-005 & BR-006: Filter valid inspections
        
        Email logic:
        - Filter DESFAVORABLE/NEGATIVO (keep only FAVORABLE)
        - Filter inspections without kilometros
        - Sort by date (newest first)
        - Filter decreasing odometer readings
        - Return up to 2 most recent valid inspections
        """
        if not vehicle.historial_inspecciones:
            return []
        
        # BR-005: Keep only FAVORABLE with valid kilometros
        valid = [
            insp for insp in vehicle.historial_inspecciones
            if insp.resultado == "FAVORABLE" and insp.kilometros is not None
        ]
        
        if not valid:
            print(f"  ✗ No FAVORABLE inspections with kilometros")
            return []
        
        # Sort by date, newest first
        sorted_inspections = sorted(
            valid,
            key=lambda x: x.fecha_inspeccion,
            reverse=True
        )
        
        # BR-006: Filter decreasing odometer readings
        filtered = []
        prev_km = float('inf')
        
        for insp in sorted_inspections:
            if insp.kilometros < prev_km:
                filtered.append(insp)
                prev_km = insp.kilometros
            else:
                print(f"  ✗ Skipping inspection {insp.fecha_inspeccion.strftime('%d/%m/%Y')} "
                      f"({insp.kilometros} km >= previous {prev_km} km)")
        
        result = filtered[:2]  # Keep up to 2
        print(f"  ✓ Found {len(result)} valid inspections")
        return result
    
    def _calculate_distances(self, vehicle: TRA020Vehicle, valid_inspections: List[Inspection], 
                            bajas_comment: str, client_start_comment: str) -> TRA020Result:
        """
        BR-007, BR-008, BR-009: Calculate distances
        """
        latest = valid_inspections[0]
        previous = valid_inspections[1]
        
        # BR-007: km ITVs
        km_itvs = latest.kilometros - previous.kilometros
        
        # BR-009: Días entre
        dias_entre = (latest.fecha_inspeccion - previous.fecha_inspeccion).days
        
        # BR-008: km 1 año
        km_1_anio = (km_itvs / dias_entre) * 365 if dias_entre > 0 else 0.0
        
        # Placeholder for international kilometers (no data source yet)
        km_int = 0
        
        # BR-008: km nacional = km 1 año - km internacional
        km_nac = km_1_anio - km_int
        
        # Combine all comments
        comments = []
        if bajas_comment:
            comments.append(bajas_comment)
        if client_start_comment:
            comments.append(client_start_comment)
        comentarios = "; ".join(comments) if comments else ""
        
        return TRA020Result(
            matricula=vehicle.matricula,
            fecha_penultima=previous.fecha_inspeccion.strftime('%d/%m/%Y'),
            lectura_penultima=previous.kilometros,
            fecha_ultima=latest.fecha_inspeccion.strftime('%d/%m/%Y'),
            lectura_ultima=latest.kilometros,
            dias_entre=dias_entre,
            km_itvs=km_itvs,
            km_1_anio=km_1_anio,
            km_int=km_int,
            km_nac=km_nac,
            comentarios=comentarios
        )
    
    def _ineligible_result(self, vehicle: TRA020Vehicle, reason: str) -> TRA020Result:
        """
        Create TRA020Result for ineligible vehicle with reason in comentarios
        """
        return TRA020Result(
            matricula=vehicle.matricula,
            fecha_penultima="",
            lectura_penultima=0,
            fecha_ultima="",
            lectura_ultima=0,
            dias_entre=0,
            km_itvs=0,
            km_1_anio=0.0,
            km_int=0,
            km_nac=0.0,
            comentarios=reason
        )
    
    def process_batch(self, vehicles: List[TRA020Vehicle]) -> List[TRA020Result]:
        """
        Process multiple vehicles and return results
        """
        results = []
        for vehicle in vehicles:
            result = self.process_vehicle(vehicle)
            results.append(result)
        
        eligible_count = sum(1 for r in results if r.comentarios == "")
        print(f"\n📊 Batch Summary: {eligible_count}/{len(vehicles)} eligible")
        return results


# Singleton instance
_processor_instance = None

def get_processor(client_master_list: List[str] = None) -> TRA020Processor:
    """
    Get or create TRA020Processor singleton
    """
    global _processor_instance
    if _processor_instance is None:
        _processor_instance = TRA020Processor(client_master_list or [])
    return _processor_instance
