"""
TRA020 POC Processor (Email-Logic Exact)
Implements the client-provided decision flow exactly.

Key differences vs the prior version:
- Single branching eligibility flow (no BR-001/BR-002 double-fail)
- Never requires arrendatario_actual to exist; falls back to rental history
- Uses the exact ineligible message for control failure:
  "El vehículo no es susceptible de generar CAEs"
- Supports non-renting historical titularities (historial_titulares)
- BAJAS comment is appended (does not block eligibility)
- ITV pair selection follows the "ignore row, use next older" rule

Output:
- If control eligibility fails -> ineligible with the exact message above.
- If control eligibility passes but ITV pair cannot be formed -> ineligible with
  "Insuficientes inspecciones válidas (necesario: 2, encontradas: X)"
- Otherwise computes km/year using the newest valid pair.
"""
from __future__ import annotations

from typing import List, Optional, Dict, Tuple
from datetime import datetime
import re
import sys

sys.path.append("/home/user/webapp/backend")

from models.tra020_models import TRA020Vehicle, TRA020Result, Inspection, OwnershipPeriod, Baja


# -----------------------------
# Normalization / Matching
# -----------------------------
def normalize_company_name(name: str) -> str:
    if not name:
        return ""
    normalized = name.upper().strip()
    normalized = normalized.replace(".", " ").replace(",", " ")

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

    normalized = re.sub(r"\s+", " ", normalized).strip()
    return normalized


class ClientMatcher:
    """
    Matches a candidate identifier (NIF/CIF or company name) against the authorized client list.
    - Exact match on NIF/CIF if provided.
    - Normalized name match otherwise.
    """

    def __init__(self, client_master_list: List[str]):
        self.raw_clients = set(client_master_list)
        self.normalized_clients: Dict[str, str] = {}
        for c in client_master_list:
            self.normalized_clients[normalize_company_name(c)] = c

    def is_authorized(self, candidate: Optional[str]) -> bool:
        if not candidate:
            return False
        if candidate in self.raw_clients:
            return True
        return normalize_company_name(candidate) in self.normalized_clients

    def debug_match(self, candidate: Optional[str]) -> str:
        if not candidate:
            return "(vacío)"
        if candidate in self.raw_clients:
            return f"exact:{candidate}"
        n = normalize_company_name(candidate)
        if n in self.normalized_clients:
            return f"norm:{candidate} -> {self.normalized_clients[n]}"
        return f"no_match:{candidate}"


# -----------------------------
# POC Processor
# -----------------------------
class TRA020Processor:
    OWNERSHIP_CUTOFF = datetime(2023, 1, 1)
    MIN_RENTAL_MONTHS = 14.0

    # Exact control-fail message required by your email logic:
    CONTROL_INELIGIBLE_MSG = "El vehículo no es susceptible de generar CAEs"

    def __init__(self, client_master_list: List[str]):
        self.matcher = ClientMatcher(client_master_list)
        print(f"✅ TRA020 POC Processor initialized with {len(client_master_list)} clients")

    # -------------------------
    # PUBLIC ENTRY
    # -------------------------
    def process_vehicle(self, vehicle: TRA020Vehicle) -> TRA020Result:
        print(f"\n🔍 Processing vehicle: {vehicle.matricula}")

        # Step A: BAJAS comment (does not gate eligibility)
        bajas_comment = self._build_bajas_comment(vehicle)

        # Step B: Control eligibility (email logic exact)
        control_ok = self._control_eligibility(vehicle)
        if not control_ok:
            # Must return exact message (and still append BAJAS if present)
            comentarios = self._join_comments(self.CONTROL_INELIGIBLE_MSG, bajas_comment)
            return self._ineligible_result(vehicle, comentarios)

        # Step C: ITV pair selection and calculations
        pair = self._select_itv_pair(vehicle.historial_inspecciones)

        if pair is None:
            # count valid rows with km among FAVORABLE after filtering outcome + km presence
            valid_rows = self._count_valid_itv_rows(vehicle.historial_inspecciones)
            msg = f"Insuficientes inspecciones válidas (necesario: 2, encontradas: {valid_rows})"
            comentarios = self._join_comments(msg, bajas_comment)
            return self._ineligible_result(vehicle, comentarios)

        ultima, penultima = pair  # newest, next older (both valid)

        try:
            return self._calculate_result(vehicle, ultima, penultima, bajas_comment)
        except Exception as e:
            comentarios = self._join_comments(f"Error en cálculo: {e}", bajas_comment)
            return self._ineligible_result(vehicle, comentarios)

    # -------------------------
    # EMAIL-LOGIC EXACT FLOW
    # -------------------------
    def _control_eligibility(self, vehicle: TRA020Vehicle) -> bool:
        """
        Exact flow:
        1) If titular_actual is client -> OK
        2) else if renting:
              2a) if current user is client -> OK
              2b) else if any client renting period > 14 months -> OK
              else -> FAIL
           else (not renting):
              check historical titularities: any client period > 14 months -> OK
              else -> FAIL
        """
        # Step 1: Titular must show client
        if self.matcher.is_authorized(vehicle.titular_actual_nif_cif) or self.matcher.is_authorized(vehicle.titular_actual_nombre):
            print(f"  ✓ Control: titular actual autorizado ({self.matcher.debug_match(vehicle.titular_actual_nombre)})")
            return True

        # Step 2: Renting?
        if vehicle.es_renting:
            print("  ℹ Control: vehículo en renting = Sí")

            # Step 2a: current user is client?
            if self.matcher.is_authorized(vehicle.arrendatario_actual):
                print(f"  ✓ Control: arrendatario actual autorizado ({self.matcher.debug_match(vehicle.arrendatario_actual)})")
                return True

            # Step 2b: find historical renting periods for client > 14 months
            if self._has_client_period_over_14(vehicle.historial_arrendatarios):
                print("  ✓ Control: historial de renting del cliente > 14 meses")
                return True

            print("  ✗ Control: no cumple renting (actual no cliente y sin periodo > 14 meses)")
            return False

        # Step 3: Not renting -> check historical titularities
        print("  ℹ Control: vehículo en renting = No; revisar historial titulares")
        if self._has_client_period_over_14(vehicle.historial_titulares):
            print("  ✓ Control: historial de titularidad del cliente > 14 meses")
            return True

        print("  ✗ Control: sin titularidad del cliente > 14 meses")
        return False

    def _has_client_period_over_14(self, periods: List[OwnershipPeriod]) -> bool:
        """
        Returns True if any period belongs to client AND lasts strictly more than 14 months.
        Email says: "more than 14 months" -> use ">" (not ">=").
        """
        for p in periods or []:
            if not p or not p.nombre:
                continue
            if self.matcher.is_authorized(p.nombre):
                months = p.duration_months()
                if months > self.MIN_RENTAL_MONTHS:
                    return True
        return False

    # -------------------------
    # BAJAS COMMENT (append)
    # -------------------------
    def _build_bajas_comment(self, vehicle: TRA020Vehicle) -> str:
        """
        Email requirement:
        If BAJAS after 01/01/23, show:
        "Vehículo de baja del [starting date] hasta el [final date]"
        If end date not available, fall back to:
        "Vehículo de baja del [starting date]"
        """
        # Model currently only has start date; so we implement the fallback.
        for baja in vehicle.bajas or []:
            if baja and baja.is_after_2023():
                start_str = datetime.fromisoformat(baja.fecha).strftime("%d/%m/%Y")
                return f"Vehículo de baja del {start_str}"
        return ""

    # -------------------------
    # ITV SELECTION (email rules)
    # -------------------------
    def _normalize_resultado(self, r: Optional[str]) -> str:
        if not r:
            return ""
        r = r.strip().upper()
        # Accept common variants
        if r == "NEGATIVO":
            return "NEGATIVA"
        return r

    def _is_row_usable(self, ins: Inspection) -> bool:
        """
        Email logic:
        - Ignore if resultado is DESFAVORABLE or NEGATIVO/NEGATIVA
        - Ignore if kilómetros missing
        """
        if ins is None:
            return False
        res = self._normalize_resultado(ins.resultado)
        if res in {"DESFAVORABLE", "NEGATIVO", "NEGATIVA"}:
            return False
        if ins.kilometros is None:
            return False
        return True

    def _select_itv_pair(self, inspections: List[Inspection]) -> Optional[Tuple[Inspection, Inspection]]:
        """
        Select newest valid pair following email logic:

        Iterate newest->older. Ignore rows with:
          - resultado DESFAVORABLE/NEGATIVO
          - missing km
        Also ignore candidate older row if it creates decreasing km:
          - If older.km > newer.km, skip that older row and keep searching upward.

        Returns (ultima, penultima) where:
          ultima is newest usable row
          penultima is the next older usable row that satisfies km monotonicity.
        """
        if not inspections:
            return None

        # Sort by parsed date descending (newest first)
        sorted_ins = sorted(inspections, key=lambda x: x.get_fecha_date(), reverse=True)

        # Find newest usable as ultima
        ultima = None
        for ins in sorted_ins:
            if self._is_row_usable(ins):
                ultima = ins
                break
        if ultima is None:
            return None

        # Find next older usable as penultima that does NOT violate km monotonicity
        for older in sorted_ins[sorted_ins.index(ultima) + 1 :]:
            if not self._is_row_usable(older):
                continue
            # Email rule: if km decreases (older has higher than newer), ignore that row and consider next older
            if older.kilometros is not None and ultima.kilometros is not None and older.kilometros > ultima.kilometros:
                continue
            return (ultima, older)

        return None

    def _count_valid_itv_rows(self, inspections: List[Inspection]) -> int:
        if not inspections:
            return 0
        return sum(1 for i in inspections if self._is_row_usable(i))

    # -------------------------
    # CALCULATION
    # -------------------------
    def _calculate_result(
        self,
        vehicle: TRA020Vehicle,
        ultima: Inspection,
        penultima: Inspection,
        bajas_comment: str,
    ) -> TRA020Result:
        km_itvs = (ultima.kilometros or 0) - (penultima.kilometros or 0)

        fecha_ultima = ultima.get_fecha_date()
        fecha_penultima = penultima.get_fecha_date()
        dias_entre = (fecha_ultima - fecha_penultima).days
        if dias_entre <= 0:
            raise ValueError("Días entre inspecciones inválido")

        km_1_anio = (km_itvs / dias_entre) * 365.0

        km_int = vehicle.tra020_km_int or 0
        km_nac = km_1_anio - km_int

        # First 5 columns must reflect the chosen pair
        fecha_ultima_str = fecha_ultima.strftime("%d/%m/%Y")
        fecha_penultima_str = fecha_penultima.strftime("%d/%m/%Y")

        return TRA020Result(
            matricula=vehicle.matricula,
            fecha_penultima=fecha_penultima_str,
            lectura_penultima=penultima.kilometros or 0,
            fecha_ultima=fecha_ultima_str,
            lectura_ultima=ultima.kilometros or 0,
            dias_entre=dias_entre,
            km_itvs=km_itvs,
            km_1_anio=round(km_1_anio, 2),
            km_int=km_int,
            km_nac=round(km_nac, 2),
            comentarios=bajas_comment or "",
        )

    # -------------------------
    # UTIL
    # -------------------------
    def _join_comments(self, primary: str, extra: str) -> str:
        primary = (primary or "").strip()
        extra = (extra or "").strip()
        if primary and extra:
            return f"{primary}; {extra}"
        return primary or extra

    def _ineligible_result(self, vehicle: TRA020Vehicle, reason: str) -> TRA020Result:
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
        
        eligible_count = sum(1 for r in results if not r.comentarios or "susceptible" not in r.comentarios.lower())
        print(f"\n✅ Batch complete: {eligible_count}/{len(vehicles)} eligible")
        
        return results


# Singleton instance
_processor_instance: Optional[TRA020Processor] = None


def get_processor(client_master_list: Optional[List[str]] = None) -> TRA020Processor:
    global _processor_instance
    if _processor_instance is None:
        _processor_instance = TRA020Processor(client_master_list or [])
    return _processor_instance
