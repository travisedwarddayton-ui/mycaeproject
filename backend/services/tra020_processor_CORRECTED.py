"""
TRA020 Business Rules Processor - CORRECTED VERSION
Implements EXACT logic from email specification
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
    Processes vehicles according to TRA020 business rules - EXACT EMAIL LOGIC
    
    Email Logic Flow:
    1. If titular is client → calculate
    2. Else if renting:
       2a. If current arrendatario is client → calculate
       2b. Else if any client rental period > 14 months → calculate
       2c. Else → reject with exact message
    3. Else → reject with exact message
    4. Check BAJAS (append to comments)
    5. Select valid ITV pair (newest consecutive pair, both FAVORABLE, both have km, km_newer >= km_older)
    6. Calculate distances
    """
    
    OWNERSHIP_CUTOFF = datetime(2023, 1, 1)
    MIN_RENTAL_MONTHS = 14  # Changed to > 14 not >= 14
    REJECTION_MESSAGE = "El vehículo no es susceptible de generar CAEs"
    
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
        Process vehicle according to EXACT email logic
        
        Args:
            vehicle: TRA020Vehicle instance
        
        Returns:
            TRA020Result with calculations or rejection
        """
        print(f"\n🔍 Processing vehicle: {vehicle.matricula}")
        
        # Step 1-3: Check eligibility (single unified check)
        is_eligible, control_reason = self._check_eligibility(vehicle)
        
        if not is_eligible:
            print(f"❌ {vehicle.matricula}: {control_reason}")
            return self._ineligible_result(vehicle, control_reason)
        
        # Step 4: Check BAJAS (informational, doesn't block)
        bajas_comment = self._check_bajas_post_2023(vehicle)
        
        # Step 5: Select valid ITV pair
        valid_pair = self._select_valid_itv_pair(vehicle)
        
        if not valid_pair:
            reason = f"Insuficientes inspecciones válidas (necesario: 2 con kilometraje)"
            print(f"❌ {vehicle.matricula}: {reason}")
            # Append BAJAS if exists
            if bajas_comment:
                reason = f"{reason}; {bajas_comment}"
            return self._ineligible_result(vehicle, reason)
        
        # Step 6: Calculate distances
        try:
            result = self._calculate_distances(vehicle, valid_pair, bajas_comment)
            print(f"✅ {vehicle.matricula}: Eligible - km 1 año = {result.km_1_anio:.2f}")
            return result
        except Exception as e:
            error_msg = f"Error en cálculo: {str(e)}"
            if bajas_comment:
                error_msg = f"{error_msg}; {bajas_comment}"
            print(f"❌ {vehicle.matricula}: {error_msg}")
            return self._ineligible_result(vehicle, error_msg)
    
    def _check_eligibility(self, vehicle: TRA020Vehicle) -> Tuple[bool, str]:
        """
        EXACT EMAIL LOGIC: Single eligibility check (not separate BR-001 + BR-002)
        
        Flow:
        1. If titular is client → eligible
        2. Else if renting:
           2a. If current arrendatario is client → eligible
           2b. Else if any client rental period > 14 months → eligible
           2c. Else → reject
        3. Else → reject
        
        Returns:
            (is_eligible, reason_if_not)
        """
        # Step 1: Check if titular (owner) is client
        if self._is_client(vehicle.titular_actual_nombre, vehicle.titular_actual_nif_cif, "owner"):
            print(f"  ✓ Titular is client")
            return True, ""
        
        # Step 2: Check renting
        if vehicle.es_renting:
            print(f"  → Vehicle is rented, checking arrendatario...")
            
            # Step 2a: Check current arrendatario
            current_renter = vehicle.arrendatario_actual
            if current_renter and self._is_client(current_renter, None, "current renter"):
                print(f"  ✓ Current arrendatario is client")
                return True, ""
            
            # Step 2b: Check rental history (> 14 months, not >= 14)
            print(f"  → Current arrendatario not client, checking rental history...")
            for period in vehicle.historial_arrendatarios:
                if self._is_client(period.nombre, None, "rental period"):
                    months = period.duration_months()
                    print(f"    Found client rental: {period.nombre} ({months:.1f} months)")
                    if months > self.MIN_RENTAL_MONTHS:  # Strictly > not >=
                        print(f"  ✓ Client rental period > {self.MIN_RENTAL_MONTHS} months")
                        return True, ""
            
            # Step 2c: Reject (no client rental > 14 months)
            print(f"  ✗ No client rental period > {self.MIN_RENTAL_MONTHS} months")
            return False, self.REJECTION_MESSAGE
        
        # Step 3: Not rented and titular not client → reject
        print(f"  ✗ Titular not client and not rented")
        return False, self.REJECTION_MESSAGE
    
    def _is_client(self, name: Optional[str], nif_cif: Optional[str], context: str) -> bool:
        """
        Check if name or NIF/CIF matches a client (with normalization)
        
        Args:
            name: Company name
            nif_cif: NIF/CIF tax ID
            context: Description for logging
        
        Returns:
            True if matches client
        """
        # Try NIF/CIF first (exact match)
        if nif_cif and nif_cif in self.clients:
            print(f"    ✓ Matched by NIF/CIF: {nif_cif} ({context})")
            return True
        
        # Try normalized name
        if name:
            normalized = normalize_company_name(name)
            if normalized in self.normalized_clients:
                original = self.normalized_clients[normalized]
                print(f"    ✓ Matched by name: {name} → {original} ({context})")
                return True
        
        return False
    
    def _check_bajas_post_2023(self, vehicle: TRA020Vehicle) -> str:
        """
        Check for BAJAS after 01/01/2023 - EXACT FORMAT
        
        Returns:
            "Vehículo de baja del [start] hasta el [end]" or ""
        """
        for baja in vehicle.bajas:
            if baja.is_after_2023():
                fecha_inicio = datetime.fromisoformat(baja.fecha).strftime('%d/%m/%Y')
                # TODO: Add fecha_fin to model if available
                # For now, format as best we can
                comment = f"Vehículo de baja del {fecha_inicio}"
                print(f"  ⚠ BAJA found after 2023: {fecha_inicio}")
                return comment
        
        print(f"  ✓ No BAJAS after 2023")
        return ""
    
    def _select_valid_itv_pair(self, vehicle: TRA020Vehicle) -> Optional[Tuple[Inspection, Inspection]]:
        """
        Select valid ITV pair according to EXACT EMAIL LOGIC
        
        Logic:
        - Both FAVORABLE
        - Both have kilometros
        - km_newer >= km_older (chronologically correct)
        - Select NEWEST consecutive pair that meets criteria
        
        Returns:
            (ultima, penultima) or None
        """
        inspections = vehicle.historial_inspecciones
        
        # Filter FAVORABLE with kilometros
        favorable = [i for i in inspections if i.is_favorable() and i.kilometros is not None]
        print(f"  ITV: {len(favorable)} FAVORABLE with km (total: {len(inspections)})")
        
        if len(favorable) < 2:
            return None
        
        # Sort by PARSED date descending (newest first)
        favorable.sort(key=lambda x: x.get_fecha_date(), reverse=True)
        
        # Find newest consecutive pair where km_newer >= km_older
        for i in range(len(favorable) - 1):
            newer = favorable[i]
            older = favorable[i + 1]
            
            if newer.kilometros >= older.kilometros:
                print(f"  ✓ Selected ITV pair:")
                print(f"    Última: {newer.fecha} ({newer.kilometros:,} km)")
                print(f"    Penúltima: {older.fecha} ({older.kilometros:,} km)")
                return (newer, older)
            else:
                print(f"  ✗ Skipped pair (km decreasing): {newer.fecha} ({newer.kilometros}) < {older.fecha} ({older.kilometros})")
        
        print(f"  ✗ No valid ITV pair found (all have decreasing km)")
        return None
    
    def _calculate_distances(
        self, 
        vehicle: TRA020Vehicle, 
        valid_pair: Tuple[Inspection, Inspection],
        bajas_comment: str
    ) -> TRA020Result:
        """
        Calculate distances - EXACT EMAIL FORMULAS
        
        Formula:
        - km ITVs = Lectura última - Lectura penúltima
        - Días entre = (Fecha última - Fecha penúltima) in days
        - km 1 año = (km ITVs / Días entre) × 365
        - km nac = km 1 año - km int
        """
        ultima, penultima = valid_pair
        
        # Calculate
        km_itvs = ultima.kilometros - penultima.kilometros
        fecha_ultima = ultima.get_fecha_date()
        fecha_penultima = penultima.get_fecha_date()
        dias_entre = (fecha_ultima - fecha_penultima).days
        
        if dias_entre == 0:
            raise ValueError("Días entre inspecciones es 0")
        
        km_1_anio = (km_itvs / dias_entre) * 365
        km_int = vehicle.tra020_km_int  # Default is 0
        km_nac = km_1_anio - km_int
        
        print(f"  ✓ Calculations:")
        print(f"    km ITVs: {km_itvs:,}")
        print(f"    Días entre: {dias_entre}")
        print(f"    km 1 año: {km_1_anio:.2f}")
        print(f"    km nac: {km_nac:.2f}")
        
        # Format dates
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
            comentarios=bajas_comment,  # BAJAS only (if eligible)
            is_eligible=True  # NEW: explicit flag
        )
    
    def _ineligible_result(self, vehicle: TRA020Vehicle, reason: str) -> TRA020Result:
        """
        Create ineligible result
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
            comentarios=reason,
            is_eligible=False  # NEW: explicit flag
        )
    
    def process_batch(self, vehicles: List[TRA020Vehicle]) -> List[TRA020Result]:
        """
        Process multiple vehicles
        
        Args:
            vehicles: List of TRA020Vehicle instances
        
        Returns:
            List of TRA020Result
        """
        print(f"\n📊 Processing batch of {len(vehicles)} vehicles")
        results = []
        
        for vehicle in vehicles:
            result = self.process_vehicle(vehicle)
            results.append(result)
        
        # Count eligible using is_eligible flag
        eligible_count = sum(1 for r in results if r.is_eligible)
        print(f"\n✅ Batch complete: {eligible_count}/{len(vehicles)} eligible")
        
        return results


# Singleton instance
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
            client_master_list = []
        _processor_instance = TRA020Processor(client_master_list)
    return _processor_instance
