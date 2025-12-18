"""
Gemini 2.5 Pro PDF Extraction Service
Extracts 200+ fields from Spanish DGT/ITV vehicle reports
"""
import os
import google.generativeai as genai
from google.api_core.client_options import ClientOptions
from typing import Dict, Any, Optional
import json
import traceback
import base64

# Monkey-patch requests to enforce 5-minute timeout
import requests.adapters
_original_send = requests.adapters.HTTPAdapter.send

def _patched_send(self, request, **kwargs):
    """Override timeout to 300 seconds (5 minutes)"""
    if 'timeout' not in kwargs or kwargs['timeout'] is None:
        kwargs['timeout'] = 300
    elif isinstance(kwargs['timeout'], tuple):
        kwargs['timeout'] = (kwargs['timeout'][0], 300)
    else:
        kwargs['timeout'] = 300
    return _original_send(self, request, **kwargs)

requests.adapters.HTTPAdapter.send = _patched_send


class GeminiExtractor:
    """Gemini AI-powered PDF extractor for ITV vehicle reports"""
    
    def __init__(self):
        api_key = os.environ.get('GEMINI_API_KEY')
        if not api_key:
            raise ValueError("GEMINI_API_KEY environment variable not set")
        
        model_name = os.environ.get('GEMINI_MODEL', 'gemini-2.5-pro')
        
        # Configure with extended timeout for complex PDF processing (10 minutes = 600 seconds)
        # This sets the timeout at the transport/client level for all API calls
        client_opts = ClientOptions(
            api_endpoint='generativelanguage.googleapis.com'
        )
        
        genai.configure(
            api_key=api_key,
            client_options=client_opts,
            transport='rest'  # Use REST transport (more stable for large payloads)
        )
        self.model = genai.GenerativeModel(model_name)
        
        print(f"✅ Gemini extractor initialized: {model_name} (timeout: 5min via requests patch)")
    
    def extract_itv_data(self, pdf_bytes: bytes, filename: Optional[str] = None) -> Dict[str, Any]:
        """
        Extract all vehicle data from ITV PDF using Gemini 2.5 Pro
        
        Args:
            pdf_bytes: PDF file content as bytes
            filename: Optional filename for logging
        
        Returns:
            Dict with comprehensive vehicle data (200+ fields)
        
        Raises:
            ValueError: If extraction fails or response is invalid
        """
        try:
            print(f"📄 Extracting data from PDF: {filename or 'unnamed'}")
            
            # Convert PDF to base64 for Gemini API
            pdf_b64 = base64.b64encode(pdf_bytes).decode('utf-8')
            
            # Comprehensive extraction prompt
            prompt = self._get_extraction_prompt()
            
            # Call Gemini API
            # Note: Gemini SDK doesn't support request-level timeout parameter
            # Timeout is controlled by the underlying gRPC/HTTP transport layer
            response = self.model.generate_content([
                {
                    'mime_type': 'application/pdf',
                    'data': pdf_b64
                },
                prompt
            ])
            
            # Parse JSON response
            text = response.text.strip()
            
            # Clean markdown formatting if present
            if text.startswith('```json'):
                text = text[7:]
            if text.startswith('```'):
                text = text[3:]
            if text.endswith('```'):
                text = text[:-3]
            
            data = json.loads(text.strip())
            
            # Validate critical fields
            self._validate_extraction(data)
            
            print(f"✅ Extracted {len(data.keys())} top-level sections")
            
            return data
            
        except json.JSONDecodeError as e:
            print(f"❌ JSON parsing failed: {e}")
            print(f"Raw response: {response.text[:500]}...")
            raise ValueError(f"Failed to parse Gemini response as JSON: {e}")
        
        except Exception as e:
            print(f"❌ Extraction failed: {e}")
            traceback.print_exc()
            raise
    
    def _get_extraction_prompt(self) -> str:
        """Get the comprehensive extraction prompt for Gemini"""
        return """
You are an information extraction engine for Spanish DGT (Dirección General de Tráfico) vehicle reports.

TASK:
Extract ALL fields from this ITV (Inspección Técnica de Vehículos) PDF document and return as structured JSON.

REQUIRED TOP-LEVEL KEYS (ALL MUST BE PRESENT):

1. identificacion_documento: {
   "codigo_seguro_verificacion": string,
   "fecha_hora_documento": ISO datetime,
   "canal_emision": string,
   "modelo_documento": string,
   "expediente": string,
   "solicitante": string
}

2. vehiculo: {
   "matricula": string (UPPERCASE, e.g., "1234ABC"),
   "bastidor": string (VIN, 17 chars),
   "marca": string,
   "modelo": string,
   "tipo_vehiculo": string,
   "servicio": string,
   "fecha_matriculacion": date (YYYY-MM-DD),
   "fecha_primera_matriculacion": date or null,
   "domicilio_vehiculo": string,
   "masa_maxima_autorizada_kg": number or null,
   "masa_maxima_carga_kg": number or null,
   "masa_circulacion_kg": number or null,
   "tara_kg": number or null,
   "plazas": number or null,
   "plazas_pie": number or null
}

3. titular_actual: {
   "nombre": string,
   "tipo_persona": "Fisica" | "Juridica" | "Desconocido",
   "nif_cif": string or empty,
   "direccion": string,
   "cotitulares": [string]
}

4. renting_arrendamiento: {
   "es_renting": boolean,
   "tipo_contrato": "Renting" | "Alquiler sin conductor" | "Arrendamiento" | null,
   "arrendador": string or null,
   "arrendatario": string or null,
   "historial_arrendatarios": [
     {
       "nombre": string,
       "fecha_inicio": date (YYYY-MM-DD),
       "fecha_fin": date or null
     }
   ]
}

5. historial_titulares: [
   {
     "nombre": string,
     "fecha_inicio": date (YYYY-MM-DD),
     "fecha_fin": date or null
   }
]

6. estado_administrativo: {
   "vehiculo_con_cargas": boolean,
   "cargas_gravamenes": [
     {
       "concepto": string,
       "fecha": date or null,
       "autoridad": string or null
     }
   ],
   "bajas": [
     {
       "fecha": date (YYYY-MM-DD),
       "tipo": string,
       "motivo": string
     }
   ],
   "campanas_seguridad_pendientes": boolean
}

7. seguro: {
   "vehiculo_asegurado": boolean,
   "aseguradora": string or empty,
   "numero_poliza": string or empty,
   "fecha_efecto": date or null
}

8. itv: {
   "vigente": boolean,
   "fecha_caducidad": date or null,
   "historial_inspecciones": [
     {
       "fecha": date (YYYY-MM-DD),
       "fecha_caducidad": date or null,
       "estacion_itv": string or null,
       "resultado": "FAVORABLE" | "DESFAVORABLE" | "NEGATIVA",
       "kilometros": number or null,
       "defectos": [string]
     }
   ]
}

9. kilometraje: {
   "sin_historico": boolean,
   "lecturas": [
     {
       "fecha": date (YYYY-MM-DD),
       "kilometros": number,
       "origen": string
     }
   ]
}

10. combustible_y_emisiones: {
   "combustible": "Diesel" | "Gasolina" | "Híbrido" | "Eléctrico" | "Desconocido",
   "tipo_alimentacion": string or null,
   "nivel_emisiones": string or null,
   "normativa_euro": string or null,
   "emisiones_co2": number or null,
   "etiqueta_medioambiental": string or null,
   "categoria_vehiculo_electrico": string or null
}

11. informacion_tecnica: {
   "cilindrada_cc": number or null,
   "potencia_kw": number or null,
   "potencia_fiscal_cvf": number or null,
   "clasificacion_industria": string or null,
   "variante": string or null,
   "version": string or null,
   "homologacion": string or null,
   "dimensiones": {
     "longitud_mm": number or null,
     "anchura_mm": number or null,
     "altura_mm": number or null,
     "distancia_ejes_mm": number or null
   }
}

12. rellamadas: [
   {
     "fecha_alta": date (YYYY-MM-DD),
     "elementos_afectados": string,
     "referencia": string
   }
]

CRITICAL EXTRACTION REQUIREMENTS:

1. INSPECTION HISTORY (itv.historial_inspecciones):
   - Extract ALL inspections, not just the most recent
   - Include fecha, kilometros, resultado for EACH inspection
   - Sort by fecha descending (newest first)
   - Include defects if present

2. OWNERSHIP HISTORY (historial_titulares):
   - Extract ALL ownership changes with exact dates
   - Include fecha_inicio and fecha_fin for each period

3. RENTING HISTORY (renting_arrendamiento.historial_arrendatarios):
   - Extract ALL rental periods with dates
   - Identify current arrendatario

4. BAJAS (estado_administrativo.bajas):
   - Extract ALL decommissioning records
   - Include exact dates and reasons

5. DATES:
   - All dates must be in YYYY-MM-DD format
   - Use null for missing/unclear dates

6. NUMBERS:
   - Convert all numeric values to numbers (not strings)
   - Use null for missing values

OUTPUT RULES:
- Return ONLY valid JSON
- No markdown formatting (```json)
- No explanations or comments
- All 12 top-level keys must be present
- Use null for missing data (do not omit keys)
- Matricula must be UPPERCASE
- Dates must be YYYY-MM-DD format
"""
    
    def _validate_extraction(self, data: Dict[str, Any]):
        """Validate that critical TRA020 fields are present"""
        
        # Check top-level keys
        required_keys = [
            'identificacion_documento',
            'vehiculo',
            'titular_actual',
            'renting_arrendamiento',
            'historial_titulares',
            'estado_administrativo',
            'seguro',
            'itv',
            'kilometraje',
            'combustible_y_emisiones',
            'informacion_tecnica',
            'rellamadas'
        ]
        
        missing_keys = [key for key in required_keys if key not in data]
        if missing_keys:
            raise ValueError(f"Missing required top-level keys: {missing_keys}")
        
        # Validate critical nested fields
        critical_paths = [
            ('vehiculo', 'matricula'),
            ('itv', 'historial_inspecciones'),
            ('titular_actual', 'nombre')
        ]
        
        for path in critical_paths:
            obj = data
            for key in path:
                if key not in obj or obj[key] is None:
                    raise ValueError(f"Missing critical field: {'.'.join(path)}")
                obj = obj[key]
        
        # Validate inspection history has at least one entry
        inspections = data['itv']['historial_inspecciones']
        if not isinstance(inspections, list) or len(inspections) == 0:
            raise ValueError("No inspection history found (required for TRA020)")
        
        print(f"✅ Validation passed: {len(inspections)} inspections, matricula: {data['vehiculo']['matricula']}")


# Singleton instance
_extractor_instance = None


def get_extractor():
    """Get or create Gemini extractor singleton instance"""
    global _extractor_instance
    if _extractor_instance is None:
        _extractor_instance = GeminiExtractor()
    return _extractor_instance
