"""
TRA020 Business Rules Processor
Implements BR-001 through BR-009 for vehicle eligibility and distance calculations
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
    # This handles "A." → "A " instead of "A" which then combines with next word
    normalized = normalized.replace(".", " ").replace(",", " ")
    
    # Normalize legal suffixes (order matters - longest first)
    suffix_mappings = {
        "S  L  U": "SLU",  # Handle extra spaces from punctuation removal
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
    
    Business Rules:
    - BR-001: Client ownership validation
    - BR-002: Renting status check
    - BR-002a: Current renter validation
    - BR-002b: 14-month rental requirement
    - BR-003: Historical ownership tracking
    - BR-004: Post-2023 ownership rule (01/01/2023 cutoff)
    - BR-005: Filter DESFAVORABLE/NEGATIVO inspections
    - BR-006: Skip decreasing odometer readings
    - BR-007: Distance calculations (km ITVs, Días entre, km 1 año)
    - BR-008: National km = Total - International
    - BR-009: Tachograph integration (stub)
    """
    
    OWNERSHIP_CUTOFF = datetime(2023, 1, 1)
    MIN_RENTAL_MONTHS = 14
    
    def __init__(self, client_master_list: List[str]):
        """
        Initialize processor with client master list
        
        Args:
            client_master_list: List of client NIF/CIF or company names for BR-001 validation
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
        Process a single vehicle through all TRA020 business rules
        Collects ALL rule violations instead of stopping at first failure
        
        Args:
            vehicle: TRA020Vehicle instance with all data
        
        Returns:
            TRA020Result with calculations or all ineligibility reasons
        """
        print(f"\n🔍 Processing vehicle: {vehicle.matricula}")
        
        violations = []  # Collect all rule violations
        
        # BR-001: Check client ownership
        eligible, reason = self._check_ownership(vehicle)
        if not eligible:
            violations.append(f"BR-001: {reason}")
        
        # BR-002: Check renting status and requirements
        eligible, reason = self._check_renting(vehicle)
        if not eligible:
            violations.append(f"BR-002: {reason}")
        
        # BR-004: Check post-2023 ownership changes and BAJAS
        bajas_comment = self._check_bajas_post_2023(vehicle)
        
        # BR-005 & BR-006: Filter valid inspections
        valid_inspections = self._filter_valid_inspections(vehicle)
        
        if len(valid_inspections) < 2:
            reason = f"Insuficientes inspecciones válidas (necesario: 2, encontradas: {len(valid_inspections)})"
            violations.append(f"BR-005: {reason}")
        
        # If ANY violations exist, return ineligible with all reasons
        if violations:
            combined_reason = "; ".join(violations)
            print(f"❌ {vehicle.matricula}: Not eligible - {len(violations)} violation(s)")
            for v in violations:
                print(f"   - {v}")
            return self._ineligible_result(vehicle, combined_reason)
        
        # BR-007: Calculate distances (only if no violations)
        try:
            result = self._calculate_distances(vehicle, valid_inspections, bajas_comment)
            print(f"✅ {vehicle.matricula}: Eligible - km 1 año = {result.km_1_anio:.2f}")
            return result
        except Exception as e:
            print(f"❌ {vehicle.matricula}: Calculation error: {e}")
            return self._ineligible_result(vehicle, f"Error en cálculo: {str(e)}")
    
    def _check_ownership(self, vehicle: TRA020Vehicle) -> Tuple[bool, str]:
        """
        BR-001: Client ownership validation
        
        Check if vehicle is owned by client or client is current renter
        Uses normalized name matching for Spanish company names
        """
        # Check by NIF/CIF (exact match - preferred)
        if vehicle.titular_actual_nif_cif:
            if vehicle.titular_actual_nif_cif in self.clients:
                print(f"  ✓ BR-001: Current owner is client by NIF/CIF ({vehicle.titular_actual_nif_cif})")
                return True, ""
        
        # Check by normalized name (handles punctuation/spacing variations)
        if vehicle.titular_actual_nombre:
            normalized_owner = normalize_company_name(vehicle.titular_actual_nombre)
            if normalized_owner in self.normalized_clients:
                original_client = self.normalized_clients[normalized_owner]
                print(f"  ✓ BR-001: Current owner is client by name")
                print(f"    PDF: {vehicle.titular_actual_nombre}")
                print(f"    Matched to client: {original_client}")
                return True, ""
        
        # Check if currently rented by client (using normalized name)
        if vehicle.es_renting and vehicle.arrendatario_actual:
            # Try exact match first (for NIF/CIF)
            if vehicle.arrendatario_actual in self.clients:
                print(f"  ✓ BR-001: Currently rented by client (exact match: {vehicle.arrendatario_actual})")
                return True, ""
            
            # Try normalized name match
            normalized_renter = normalize_company_name(vehicle.arrendatario_actual)
            if normalized_renter in self.normalized_clients:
                original_client = self.normalized_clients[normalized_renter]
                print(f"  ✓ BR-001: Currently rented by client by name")
                print(f"    PDF: {vehicle.arrendatario_actual}")
                print(f"    Matched to client: {original_client}")
                return True, ""
        
        # Build specific rejection reason with owner/renter name
        owner = vehicle.titular_actual_nombre or vehicle.titular_actual_nif_cif or "Desconocido"
        
        if vehicle.es_renting and vehicle.arrendatario_actual:
            reason = f"Arrendatario no autorizado: {vehicle.arrendatario_actual}"
        else:
            reason = f"Titular no autorizado: {owner}"
        
        print(f"  ✗ BR-001: {reason}")
        return False, reason
    
    def _check_renting(self, vehicle: TRA020Vehicle) -> Tuple[bool, str]:
        """
        BR-002, BR-002a, BR-002b: Renting validation with 14-month rule
        """
        if not vehicle.es_renting:
            # Not rented, ownership already validated in BR-001
            print(f"  ✓ BR-002: Not a rental vehicle")
            return True, ""
        
        # BR-002a: Check current renter
        if not vehicle.arrendatario_actual:
            print(f"  ✗ BR-002a: Renting vehicle but no current arrendatario")
            return False, "Vehículo en renting sin arrendatario actual"
        
        # BR-002b: Check 14-month requirement for client rental periods (using normalized names)
        client_rentals = []
        for period in vehicle.historial_arrendatarios:
            # Try exact match first
            if period.nombre in self.clients:
                client_rentals.append(period)
                print(f"  ✓ Found rental period for client (exact): {period.nombre}")
                continue
            
            # Try normalized match
            normalized_renter = normalize_company_name(period.nombre)
            if normalized_renter in self.normalized_clients:
                client_rentals.append(period)
                original_client = self.normalized_clients[normalized_renter]
                print(f"  ✓ Found rental period for client")
                print(f"    PDF: {period.nombre}")
                print(f"    Matched to client: {original_client}")
        
        if not client_rentals:
            print(f"  ✗ BR-002b: No client rental periods found")
            return False, "Sin periodos de renting para cliente autorizado"
        
        # Check if any client rental period meets 14-month requirement
        for period in client_rentals:
            months = period.duration_months()
            if months >= self.MIN_RENTAL_MONTHS:
                print(f"  ✓ BR-002b: Client rental period meets requirement ({months:.1f} months >= {self.MIN_RENTAL_MONTHS})")
                return True, ""
        
        # All periods are < 14 months
        max_months = max(p.duration_months() for p in client_rentals)
        print(f"  ✗ BR-002b: Rental period too short ({max_months:.1f} months < {self.MIN_RENTAL_MONTHS})")
        return False, f"Periodo de renting insuficiente ({max_months:.1f} meses < {self.MIN_RENTAL_MONTHS} meses)"
    
    def _check_bajas_post_2023(self, vehicle: TRA020Vehicle) -> str:
        """
        BR-004: Check for BAJAS after 01/01/2023
        
        Returns:
            Spanish comment if BAJA found, empty string otherwise
        """
        for baja in vehicle.bajas:
            if baja.is_after_2023():
                fecha_str = datetime.fromisoformat(baja.fecha).strftime('%d/%m/%Y')
                comment = f"Vehículo de baja del {fecha_str}"
                # Note: We don't have the end date in the model, would need to be added
                print(f"  ⚠ BR-004: BAJA found after 2023: {fecha_str}")
                return comment
        
        print(f"  ✓ BR-004: No BAJAS after 2023")
        return ""
    
    def _filter_valid_inspections(self, vehicle: TRA020Vehicle) -> List[Inspection]:
        """
        BR-005 & BR-006: Filter valid inspections
        
        Returns only FAVORABLE inspections without decreasing odometer readings
        """
        # BR-005: Filter only FAVORABLE results
        favorable = [i for i in vehicle.historial_inspecciones if i.is_favorable()]
        print(f"  BR-005: {len(favorable)} FAVORABLE inspections (total: {len(vehicle.historial_inspecciones)})")
        
        if not favorable:
            return []
        
        # Sort by date descending (newest first)
        favorable.sort(key=lambda x: x.fecha, reverse=True)
        
        # BR-006: Skip decreasing odometer readings
        valid = []
        last_km = None
        
        for inspection in favorable:
            if inspection.kilometros is None:
                continue
            
            # Keep if this is first or km < previous (going backwards in time)
            if last_km is None or inspection.kilometros < last_km:
                valid.append(inspection)
                last_km = inspection.kilometros
            else:
                print(f"  BR-006: Skipping inspection with increasing km: {inspection.fecha} ({inspection.kilometros} >= {last_km})")
        
        print(f"  ✓ BR-006: {len(valid)} valid inspections after odometer check")
        return valid[:2]  # Return last 2 valid inspections
    
    def _calculate_distances(
        self, 
        vehicle: TRA020Vehicle, 
        valid_inspections: List[Inspection],
        bajas_comment: str
    ) -> TRA020Result:
        """
        BR-007 & BR-008: Calculate distances and create result
        
        Formula:
        - km ITVs = Lectura última - Lectura penúltima
        - Días entre = (Fecha última - Fecha penúltima) in days
        - km 1 año = (km ITVs / Días entre) × 365
        - km nac = km 1 año - km int
        """
        ultima = valid_inspections[0]
        penultima = valid_inspections[1]
        
        # BR-007: Distance calculation
        km_itvs = ultima.kilometros - penultima.kilometros
        
        fecha_ultima = ultima.get_fecha_date()
        fecha_penultima = penultima.get_fecha_date()
        dias_entre = (fecha_ultima - fecha_penultima).days
        
        if dias_entre == 0:
            raise ValueError("Días entre inspecciones es 0")
        
        km_1_anio = (km_itvs / dias_entre) * 365
        
        # BR-008: National km (BR-009 tachograph integration - using 0 for now)
        km_int = vehicle.tra020_km_int  # Default is 0
        km_nac = km_1_anio - km_int
        
        print(f"  BR-007: km ITVs = {km_itvs}, Días = {dias_entre}, km 1 año = {km_1_anio:.2f}")
        print(f"  BR-008: km nac = {km_nac:.2f} (km 1 año - km int)")
        
        # Format dates as DD/MM/YYYY for Spanish format
        fecha_ultima_str = fecha_ultima.strftime('%d/%m/%Y')
        fecha_penultima_str = fecha_penultima.strftime('%d/%m/%Y')
        
        return TRA020Result(
            matricula=vehicle.matricula,
            fecha_penultima=fecha_penultima_str,
            lectura_penultima=penultima.kilometros,
            fecha_ultima=fecha_ultima_str,
            lectura_ultima=ultima.kilometros,
            dias_entre=dias_entre,
            km_itvs=km_itvs,
            km_1_anio=round(km_1_anio, 2),
            km_int=km_int,
            km_nac=round(km_nac, 2),
            comentarios=bajas_comment
        )
    
    def _ineligible_result(self, vehicle: TRA020Vehicle, reason: str) -> TRA020Result:
        """
        Create ineligible result with reason in Comentarios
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
        Process multiple vehicles
        
        Args:
            vehicles: List of TRA020Vehicle instances
        
        Returns:
            List of TRA020Result (eligible and ineligible)
        """
        print(f"\n📊 Processing batch of {len(vehicles)} vehicles")
        results = []
        
        for vehicle in vehicles:
            result = self.process_vehicle(vehicle)
            results.append(result)
        
        eligible_count = sum(1 for r in results if r.comentarios == "")
        print(f"\n✅ Batch complete: {eligible_count}/{len(vehicles)} eligible")
        
        return results


# Singleton instance (will be initialized with client list)
_processor_instance = None


def get_processor(client_master_list: Optional[List[str]] = None) -> TRA020Processor:
    """
    Get or create TRA020 processor singleton
    
    Args:
        client_master_list: List of client identifiers (first call only)
    """
    global _processor_instance
    if _processor_instance is None:
        if client_master_list is None:
            # Default client list (should be loaded from database in production)
            client_master_list = []
        _processor_instance = TRA020Processor(client_master_list)
    return _processor_instance
