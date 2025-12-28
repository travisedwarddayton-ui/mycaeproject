"""
TRA020 Data Models
Comprehensive vehicle data structures for TRA020 processing
"""
from typing import List, Optional, Dict, Any
from datetime import datetime
from dataclasses import dataclass, field


@dataclass
class Inspection:
    """Single ITV inspection record"""
    fecha: str  # YYYY-MM-DD
    fecha_caducidad: Optional[str]  # YYYY-MM-DD
    estacion_itv: Optional[str]
    resultado: str  # FAVORABLE, DESFAVORABLE, NEGATIVA
    kilometros: Optional[int]
    defectos: List[str] = field(default_factory=list)
    
    def is_favorable(self) -> bool:
        """Check if inspection result is FAVORABLE"""
        return self.resultado == "FAVORABLE"
    
    def get_fecha_date(self) -> datetime:
        """Convert fecha string to datetime"""
        return datetime.fromisoformat(self.fecha)


@dataclass
class OwnershipPeriod:
    """Ownership or rental period"""
    nombre: str
    fecha_inicio: str  # YYYY-MM-DD
    fecha_fin: Optional[str]  # YYYY-MM-DD or None if current
    
    def is_current(self) -> bool:
        """Check if this is the current period"""
        return self.fecha_fin is None
    
    def duration_days(self) -> int:
        """Calculate period duration in days"""
        start = datetime.fromisoformat(self.fecha_inicio)
        end = datetime.fromisoformat(self.fecha_fin) if self.fecha_fin else datetime.now()
        return (end - start).days
    
    def duration_months(self) -> float:
        """Calculate period duration in months"""
        return self.duration_days() / 30.44


@dataclass
class Baja:
    """Vehicle decommissioning record"""
    fecha: str  # YYYY-MM-DD
    tipo: str
    motivo: str
    
    def get_fecha_date(self) -> datetime:
        """Convert fecha string to datetime"""
        return datetime.fromisoformat(self.fecha)
    
    def is_after_2023(self) -> bool:
        """Check if BAJA is after 01/01/2023"""
        cutoff = datetime(2023, 1, 1)
        return self.get_fecha_date() >= cutoff


@dataclass
class TRA020Vehicle:
    """
    Complete TRA020 vehicle data structure
    Contains all fields needed for TRA020 calculations
    """
    # Basic vehicle identification
    matricula: str  # License plate (UPPERCASE)
    bastidor: str  # VIN
    marca: str
    modelo: str
    tipo_vehiculo: str
    masa_maxima_autorizada_kg: Optional[int]
    
    # Current owner
    titular_actual_nombre: str
    titular_actual_nif_cif: str
    
    # Renting information
    es_renting: bool
    tipo_contrato: Optional[str]
    arrendador: Optional[str]
    arrendatario_actual: Optional[str]
    historial_arrendatarios: List[OwnershipPeriod] = field(default_factory=list)
    
    # Ownership history
    historial_titulares: List[OwnershipPeriod] = field(default_factory=list)
    
    # Administrative status
    bajas: List[Baja] = field(default_factory=list)
    
    # ITV inspection history
    historial_inspecciones: List[Inspection] = field(default_factory=list)
    
    # Additional data
    fecha_matriculacion: Optional[str] = None
    combustible: Optional[str] = None
    
    # TRA020 calculation results (populated by processor)
    tra020_eligible: bool = False
    tra020_comentarios: str = ""
    tra020_fecha_penultima: Optional[str] = None
    tra020_lectura_penultima: Optional[int] = None
    tra020_fecha_ultima: Optional[str] = None
    tra020_lectura_ultima: Optional[int] = None
    tra020_dias_entre: Optional[int] = None
    tra020_km_itvs: Optional[int] = None
    tra020_km_1_anio: Optional[float] = None
    tra020_km_int: int = 0  # International km (from tachograph)
    tra020_km_nac: Optional[float] = None
    
    @classmethod
    def from_gemini_data(cls, data: Dict[str, Any]) -> 'TRA020Vehicle':
        """
        Create TRA020Vehicle from Gemini-extracted data
        
        Args:
            data: Full vehicle_data dictionary from Gemini API
        
        Returns:
            TRA020Vehicle instance
        """
        vehiculo = data.get('vehiculo', {})
        titular = data.get('titular_actual', {})
        renting = data.get('renting_arrendamiento', {})
        estado = data.get('estado_administrativo', {})
        itv = data.get('itv', {})
        combustible_info = data.get('combustible_y_emisiones', {})
        
        # Parse ownership history
        historial_titulares = [
            OwnershipPeriod(
                nombre=h['nombre'],
                fecha_inicio=h['fecha_inicio'],
                fecha_fin=h.get('fecha_fin')
            )
            for h in data.get('historial_titulares', [])
        ]
        
        # Parse rental history
        historial_arrendatarios = [
            OwnershipPeriod(
                nombre=h['nombre'],
                fecha_inicio=h['fecha_inicio'],
                fecha_fin=h.get('fecha_fin')
            )
            for h in renting.get('historial_arrendatarios', [])
        ]
        
        # Parse BAJAS
        bajas = [
            Baja(
                fecha=b['fecha'],
                tipo=b.get('tipo', ''),
                motivo=b.get('motivo', '')
            )
            for b in estado.get('bajas', [])
        ]
        
        # Parse inspection history
        historial_inspecciones = [
            Inspection(
                fecha=i['fecha'],
                fecha_caducidad=i.get('fecha_caducidad'),
                estacion_itv=i.get('estacion_itv'),
                resultado=i['resultado'],
                kilometros=i.get('kilometros'),
                defectos=i.get('defectos', [])
            )
            for i in itv.get('historial_inspecciones', [])
        ]
        
        return cls(
            matricula=vehiculo.get('matricula', '').upper(),
            bastidor=vehiculo.get('bastidor', ''),
            marca=vehiculo.get('marca', ''),
            modelo=vehiculo.get('modelo', ''),
            tipo_vehiculo=vehiculo.get('tipo_vehiculo', ''),
            masa_maxima_autorizada_kg=vehiculo.get('masa_maxima_autorizada_kg'),
            titular_actual_nombre=titular.get('nombre', ''),
            titular_actual_nif_cif=titular.get('nif_cif', ''),
            es_renting=renting.get('es_renting', False),
            tipo_contrato=renting.get('tipo_contrato'),
            arrendador=renting.get('arrendador'),
            arrendatario_actual=renting.get('arrendatario'),
            historial_arrendatarios=historial_arrendatarios,
            historial_titulares=historial_titulares,
            bajas=bajas,
            historial_inspecciones=historial_inspecciones,
            fecha_matriculacion=vehiculo.get('fecha_matriculacion'),
            combustible=combustible_info.get('combustible')
        )
    
    def to_dict(self) -> Dict[str, Any]:
        """Convert to dictionary for JSON serialization"""
        return {
            "matricula": self.matricula,
            "bastidor": self.bastidor,
            "marca": self.marca,
            "modelo": self.modelo,
            "tipo_vehiculo": self.tipo_vehiculo,
            "masa_maxima_autorizada_kg": self.masa_maxima_autorizada_kg,
            "titular_actual_nombre": self.titular_actual_nombre,
            "titular_actual_nif_cif": self.titular_actual_nif_cif,
            "es_renting": self.es_renting,
            "tipo_contrato": self.tipo_contrato,
            "arrendatario_actual": self.arrendatario_actual,
            "tra020_eligible": self.tra020_eligible,
            "tra020_comentarios": self.tra020_comentarios,
            "tra020_fecha_penultima": self.tra020_fecha_penultima,
            "tra020_lectura_penultima": self.tra020_lectura_penultima,
            "tra020_fecha_ultima": self.tra020_fecha_ultima,
            "tra020_lectura_ultima": self.tra020_lectura_ultima,
            "tra020_dias_entre": self.tra020_dias_entre,
            "tra020_km_itvs": self.tra020_km_itvs,
            "tra020_km_1_anio": self.tra020_km_1_anio,
            "tra020_km_int": self.tra020_km_int,
            "tra020_km_nac": self.tra020_km_nac
        }


@dataclass
class TRA020Result:
    """TRA020 processing result for output table"""
    matricula: str
    fecha_penultima: str  # DD/MM/YYYY
    lectura_penultima: int
    fecha_ultima: str  # DD/MM/YYYY
    lectura_ultima: int
    dias_entre: int
    km_itvs: int
    km_1_anio: float
    km_int: int
    km_nac: float
    comentarios: str
    is_eligible: bool = True  # Explicit eligibility flag (default True for backward compat)
    
    def to_excel_row(self) -> List[Any]:
        """
        Convert to Excel row format
        [Matrícula, Fecha penúltima, Lectura k, Fecha última, Lectura k, 
         Días entre, km ITVs, km 1 año, km int, km nac, Comentarios]
        """
        return [
            self.matricula,
            self.fecha_penultima,
            f"{self.lectura_penultima:,}".replace(',', '.'),  # Spanish thousands separator
            self.fecha_ultima,
            f"{self.lectura_ultima:,}".replace(',', '.'),
            self.dias_entre,
            f"{self.km_itvs:,}".replace(',', '.'),
            f"{self.km_1_anio:,.2f}".replace(',', '.'),
            self.km_int,
            f"{self.km_nac:,.2f}".replace(',', '.'),
            self.comentarios
        ]
    
    def to_dict(self) -> Dict[str, Any]:
        """Convert to dictionary"""
        return {
            "Matrícula": self.matricula,
            "Fecha penúlti": self.fecha_penultima,
            "Lectura k": self.lectura_penultima,
            "Fecha últ": self.fecha_ultima,
            "Lectura k_2": self.lectura_ultima,
            "Días entre": self.dias_entre,
            "km ITVs": self.km_itvs,
            "km 1 año": round(self.km_1_anio, 2),
            "km int": self.km_int,
            "km nac": round(self.km_nac, 2),
            "Comentarios": self.comentarios
        }
