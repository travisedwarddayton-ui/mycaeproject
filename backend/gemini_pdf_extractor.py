#!/usr/bin/env python3
"""
Gemini-based PDF Extraction Service for CAE Express TRA020

This service uses Google's Gemini 2.0 Flash to extract structured data
from Spanish ITV vehicle reports using multimodal understanding.
"""

import os
import sys
import json
import base64
from typing import Dict, Any, Optional
import google.generativeai as genai

# Configure Gemini API
# API key should be provided via environment variable or parameter
GEMINI_API_KEY = os.getenv('GEMINI_API_KEY') or os.getenv('GOOGLE_API_KEY')

class GeminiPDFExtractor:
    """Extract ITV report data using Gemini LLM"""
    
    def __init__(self, api_key: Optional[str] = None):
        """Initialize with API key"""
        self.api_key = api_key or GEMINI_API_KEY
        if not self.api_key:
            raise ValueError(
                "Gemini API key required. Set GEMINI_API_KEY environment variable "
                "or pass api_key parameter. Get key at: https://aistudio.google.com/app/apikey"
            )
        
        genai.configure(api_key=self.api_key)
        # Use gemini-2.5-pro for better accuracy with large/complex PDFs
        # Can be overridden with GEMINI_MODEL environment variable
        model_name = os.getenv('GEMINI_MODEL', 'gemini-2.5-pro')
        self.model = genai.GenerativeModel(model_name)
        print(f"✅ Using Gemini model: {model_name}")
    
    def extract_from_pdf(self, pdf_path_or_bytes) -> Dict[str, Any]:
        """
        Extract structured data from ITV PDF using Gemini
        
        Args:
            pdf_path_or_bytes: Path to PDF file or bytes content
            
        Returns:
            Dictionary with extracted fields matching TRA020 requirements
        """
        
        # Read PDF bytes
        if isinstance(pdf_path_or_bytes, bytes):
            pdf_bytes = pdf_path_or_bytes
        else:
            with open(pdf_path_or_bytes, 'rb') as f:
                pdf_bytes = f.read()
        
        # Encode PDF as base64 for Gemini
        pdf_base64 = base64.b64encode(pdf_bytes).decode('utf-8')
        
        # Construct prompt for structured extraction
        prompt = self._build_extraction_prompt()
        
        try:
            # For bytes input, save to temporary file for Gemini upload
            temp_file_path = None
            if isinstance(pdf_path_or_bytes, bytes):
                import tempfile
                with tempfile.NamedTemporaryFile(delete=False, suffix='.pdf') as temp_f:
                    temp_f.write(pdf_bytes)
                    temp_file_path = temp_f.name
                upload_path = temp_file_path
            else:
                upload_path = pdf_path_or_bytes
            
            # Upload PDF to Gemini
            pdf_file = genai.upload_file(
                path=upload_path,
                mime_type="application/pdf",
                display_name="ITV_Report"
            )
            
            # Generate response with JSON mode + automatic retry for rate limits
            max_retries = 3
            retry_delay = 5  # Start with 5 seconds
            
            for attempt in range(max_retries):
                try:
                    response = self.model.generate_content(
                        [prompt, pdf_file],
                        generation_config=genai.GenerationConfig(
                            response_mime_type="application/json",
                            temperature=0.1  # Low temperature for consistent extraction
                        )
                    )
                    break  # Success, exit retry loop
                    
                except Exception as api_error:
                    error_str = str(api_error)
                    
                    # Check if it's a rate limit error (429)
                    if "429" in error_str or "quota" in error_str.lower() or "rate limit" in error_str.lower():
                        if attempt < max_retries - 1:  # Not the last attempt
                            # Extract retry delay from error message if available
                            import re
                            retry_match = re.search(r'retry_delay.*?seconds:\s*(\d+)', error_str)
                            if retry_match:
                                retry_delay = int(retry_match.group(1))
                            else:
                                retry_delay = (2 ** attempt) * 5  # Exponential backoff: 5s, 10s, 20s
                            
                            print(f"⚠️ Rate limit hit (attempt {attempt + 1}/{max_retries}), retrying in {retry_delay}s...")
                            import time
                            time.sleep(retry_delay)
                        else:
                            # Last attempt failed, re-raise the error
                            raise
                    else:
                        # Not a rate limit error, re-raise immediately
                        raise
            
            # Parse JSON response
            extracted_data = json.loads(response.text)
            
            # Validate and normalize data
            result = self._normalize_extracted_data(extracted_data)
            
            # Clean up temporary file if created
            if temp_file_path:
                import os
                try:
                    os.unlink(temp_file_path)
                except:
                    pass
            
            return result
            
        except Exception as e:
            print(f"❌ Gemini extraction error: {e}", file=sys.stderr)
            
            # Clean up temporary file if created
            if 'temp_file_path' in locals() and temp_file_path:
                import os
                try:
                    os.unlink(temp_file_path)
                except:
                    pass
            
            return self._empty_result(error=str(e))
    
    def _build_extraction_prompt(self) -> str:
        """Build extraction prompt for DGT/ITV documents"""
        return """Eres un experto en análisis de documentos de la Dirección General de Tráfico (DGT) española. Tu tarea es extraer información estructurada de un informe DGT/ITV.

ESQUEMA JSON REQUERIDO (exacto, sin campos extra):
{
  "identificacion_documento": {
    "codigo_seguro_verificacion": "string",
    "fecha_hora_documento": "string (YYYY-MM-DDTHH:MM:SS)",
    "canal_emision": "string",
    "modelo_documento": "string",
    "expediente": "string",
    "solicitante": "string"
  },

  "vehiculo": {
    "matricula": "string (REQUIRED, ALWAYS UPPERCASE)",
    "bastidor": "string (VIN, exactly 17 characters or empty string)",
    "marca": "string",
    "modelo": "string",
    "tipo_vehiculo": "string",
    "servicio": "string",
    "fecha_matriculacion": "string (YYYY-MM-DD)",
    "fecha_primera_matriculacion": "string (YYYY-MM-DD or null)",
    "domicilio_vehiculo": "string",
    "masa_maxima_autorizada_kg": "number or null",
    "masa_maxima_carga_kg": "number or null",
    "masa_circulacion_kg": "number or null",
    "tara_kg": "number or null",
    "plazas": "number or null",
    "plazas_pie": "number or null"
  },

  "titular_actual": {
    "nombre": "string",
    "tipo_persona": "Fisica | Juridica | Desconocido",
    "nif_cif": "string or empty string",
    "direccion": "string",
    "cotitulares": ["string"]
  },

  "renting_arrendamiento": {
    "es_renting": "boolean",
    "tipo_contrato": "Renting | Alquiler sin conductor | Arrendamiento | null",
    "arrendador": "string or null",
    "arrendatario": "string or null",
    "historial_arrendatarios": [
      {
        "nombre": "string",
        "fecha_inicio": "string (YYYY-MM-DD)",
        "fecha_fin": "string (YYYY-MM-DD or null)"
      }
    ]
  },

  "historial_titulares": [
    {
      "nombre": "string",
      "fecha_inicio": "string (YYYY-MM-DD)",
      "fecha_fin": "string (YYYY-MM-DD or null)"
    }
  ],

  "estado_administrativo": {
    "vehiculo_con_cargas": "boolean",
    "cargas_gravamenes": [
      {
        "concepto": "string",
        "fecha": "string (YYYY-MM-DD or null)",
        "autoridad": "string or null"
      }
    ],
    "bajas": [
      {
        "fecha": "string (YYYY-MM-DD)",
        "tipo": "string",
        "motivo": "string"
      }
    ],
    "campanas_seguridad_pendientes": "boolean"
  },

  "seguro": {
    "vehiculo_asegurado": "boolean",
    "aseguradora": "string or empty string",
    "numero_poliza": "string or empty string",
    "fecha_efecto": "string (YYYY-MM-DD or null)"
  },

  INSTRUCCIONES CRÍTICAS PARA ITV:
  - Extrae TODAS las inspecciones de la tabla "HISTORIAL DE INSPECCIONES TÉCNICAS"
  - NO omitas inspecciones con campos vacíos (--- o sin datos)
  - Si Estación muestra "---", usa null
  - Si Kilómetros muestra "---" o está vacío, usa null
  - Las inspecciones de matriculación (primera inspección) suelen tener datos incompletos
  - CADA FILA de la tabla de inspecciones DEBE ser extraída
  - Incluye inspecciones con fecha_matriculacion incluso sin kilometros

  "itv": {
    "vigente": "boolean",
    "fecha_caducidad": "string (YYYY-MM-DD or null)",
    "historial_inspecciones": [
      {
        "fecha": "string (YYYY-MM-DD)",
        "fecha_caducidad": "string (YYYY-MM-DD or null)",
        "estacion_itv": "string or null",
        "resultado": "string",
        "kilometros": "number or null",
        "defectos": [
          "string (CODE + SEVERITY, e.g. '10.03 GRAVE')"
        ]
      }
    ]
  },

  "kilometraje": {
    "sin_historico": "boolean",
    "lecturas": [
      {
        "fecha": "string (YYYY-MM-DD)",
        "kilometros": "number",
        "origen": "string"
      }
    ]
  },

  "combustible_y_emisiones": {
    "combustible": "Diesel | Gasolina | Híbrido | Eléctrico | Desconocido",
    "tipo_alimentacion": "string or null",
    "nivel_emisiones": "string or null",
    "normativa_euro": "string or null",
    "emisiones_co2": "number or null",
    "etiqueta_medioambiental": "string or null",
    "categoria_vehiculo_electrico": "string or null"
  },

  "informacion_tecnica": {
    "cilindrada_cc": "number or null",
    "potencia_kw": "number or null",
    "potencia_fiscal_cvf": "number or null",
    "clasificacion_industria": "string or null",
    "variante": "string or null",
    "version": "string or null",
    "homologacion": "string or null",
    "dimensiones": {
      "longitud_mm": "number or null",
      "anchura_mm": "number or null",
      "altura_mm": "number or null",
      "distancia_ejes_mm": "number or null"
    }
  },

  "rellamadas": [
    {
      "fecha_alta": "string (YYYY-MM-DD)",
      "elementos_afectados": "string",
      "referencia": "string"
    }
  ],

  "reglas_extraccion": {
    "fechas_formato": "YYYY-MM-DD",
    "kilometros_entero": true,
    "arrays_vacios_como": [],
    "no_inferir": true,
    "no_campos_extra": true
  }
}

Devuelve SOLO el JSON válido siguiendo este esquema exactamente."""
    
    def _normalize_extracted_data(self, data: Dict[str, Any]) -> Dict[str, Any]:
        """Normalize and validate extracted data"""
        from datetime import datetime
        
        # Sort ITV inspections (newest first)
        if 'itv' in data and 'historial_inspecciones' in data['itv']:
            try:
                data['itv']['historial_inspecciones'].sort(
                    key=lambda x: datetime.strptime(x['fecha'], '%Y-%m-%d'),
                    reverse=True
                )
            except:
                pass
        
        # Sort kilometraje readings (newest first)
        if 'kilometraje' in data and 'lecturas' in data['kilometraje']:
            try:
                data['kilometraje']['lecturas'].sort(
                    key=lambda x: datetime.strptime(x['fecha'], '%Y-%m-%d'),
                    reverse=True
                )
            except:
                pass
        
        # Sort historial_titulares (newest first)
        if 'historial_titulares' in data and data['historial_titulares']:
            try:
                data['historial_titulares'].sort(
                    key=lambda x: datetime.strptime(x['fecha_inicio'], '%Y-%m-%d'),
                    reverse=True
                )
            except:
                pass
        
        # Sort historial_arrendatarios (newest first)
        if 'renting_arrendamiento' in data and 'historial_arrendatarios' in data['renting_arrendamiento']:
            try:
                data['renting_arrendamiento']['historial_arrendatarios'].sort(
                    key=lambda x: datetime.strptime(x['fecha_inicio'], '%Y-%m-%d'),
                    reverse=True
                )
            except:
                pass
        
        return data
    
    def _empty_result(self, error: str = None) -> Dict[str, Any]:
        """Return empty result structure with new schema"""
        return {
            'error': error
        }


def main():
    """Test extraction on 9638KSG.pdf"""
    import sys
    
    if len(sys.argv) < 2:
        print("Usage: python gemini_pdf_extractor.py <pdf_path> [api_key]")
        sys.exit(1)
    
    pdf_path = sys.argv[1]
    api_key = sys.argv[2] if len(sys.argv) > 2 else None
    
    print("=" * 80)
    print("🤖 GEMINI PDF EXTRACTION TEST")
    print("=" * 80)
    print()
    print(f"📄 PDF: {pdf_path}")
    print()
    
    try:
        extractor = GeminiPDFExtractor(api_key=api_key)
        result = extractor.extract_from_pdf(pdf_path)
        
        print("✅ EXTRACTION SUCCESSFUL")
        print()
        print(json.dumps(result, indent=2, ensure_ascii=False))
        
    except Exception as e:
        print(f"❌ ERROR: {e}")
        sys.exit(1)


if __name__ == '__main__':
    main()
