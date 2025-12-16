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
  "matricula": "string",
  "bastidor": "string",
  "titular_actual": { "nombre": "string", "nif_cif": "string", "direccion": "string" },
  "renting": { "es_renting": "boolean", "arrendador": "string o null", "arrendatario": "string o null" },
  "datos_vehiculo": { "tipo_vehiculo": "string", "marca": "string", "modelo": "string", "fecha_matriculacion": "string (YYYY-MM-DD)", "masa_maxima_autorizada_kg": "number o null" },
  "seguro": { "compania": "string", "numero_poliza": "string", "fecha_efecto": "string (YYYY-MM-DD)" },
  "combustible": "Diesel | Gasolina | Híbrido | Eléctrico | Desconocido",
  "historial_titulares": [ { "nombre": "string", "fecha_inicio": "string (YYYY-MM-DD)", "fecha_fin": "string (YYYY-MM-DD) o null" } ],
  "bajas_post_2023": [ { "fecha": "string (YYYY-MM-DD)", "tipo": "string", "motivo": "string" } ],
  "inspecciones_tecnicas": [ { "fecha": "string (YYYY-MM-DD)", "kilometros": "number o null", "resultado": "string", "fecha_limite": "string (YYYY-MM-DD) o null", "defectos": ["string"] o [] } ],
  "lecturas_cuentakilometros": [ { "fecha": "string (YYYY-MM-DD)", "kilometros": "number", "origen": "string" } ]
}

COMBUSTIBLE DETECTION (CRITICAL):
- Search entire document for: "Diésel", "Diesel", "Gasolina", "Híbrido", "Eléctrico", "Gasóleo", "Hybrid", "BLUEHDI", "TDI", "E-TECH"
- Assign "combustible" field accordingly
- TRA010 elegible = true ONLY if combustible == "Diesel"

REGLAS CRÍTICAS (OBLIGATORIAS):
1. MATRÍCULA siempre en mayúsculas
2. BASTIDOR = VIN completo de 17 caracteres
3. RENTING: si aparece "Renting: Sí" o "Alquiler sin conductor" → es_renting = true
4. Busca historial de titulares en TODAS las páginas
5. Si dice cualquier variante de "sin histórico de kilometraje" → lecturas_cuentakilometros = []
6. Defectos: incluye código + gravedad (ej: "10.03 GRAVE")
7. Fechas: SIEMPRE YYYY-MM-DD
8. Km: número entero sin puntos
9. Arrays vacíos = [] nunca null
10. Si no existe el campo → null (excepto arrays)

Devuelve SOLO el JSON válido."""
    
    def _normalize_extracted_data(self, data: Dict[str, Any]) -> Dict[str, Any]:
        """Normalize and validate extracted data"""
        from datetime import datetime
        
        # Ensure inspecciones_tecnicas is sorted newest first
        if 'inspecciones_tecnicas' in data and data['inspecciones_tecnicas']:
            try:
                data['inspecciones_tecnicas'].sort(
                    key=lambda x: datetime.strptime(x['fecha'], '%Y-%m-%d'),
                    reverse=True
                )
            except:
                pass  # Keep original order if date parsing fails
        
        # Ensure lecturas_cuentakilometros is sorted newest first
        if 'lecturas_cuentakilometros' in data and data['lecturas_cuentakilometros']:
            try:
                data['lecturas_cuentakilometros'].sort(
                    key=lambda x: datetime.strptime(x['fecha'], '%Y-%m-%d'),
                    reverse=True
                )
            except:
                pass
        
        # Ensure historial_titulares is sorted newest first
        if 'historial_titulares' in data and data['historial_titulares']:
            try:
                data['historial_titulares'].sort(
                    key=lambda x: datetime.strptime(x['fecha_inicio'], '%Y-%m-%d'),
                    reverse=True
                )
            except:
                pass
        
        # Ensure required fields exist with correct defaults
        required_fields = {
            'matricula': None,
            'bastidor': None,
            'titular_actual': {'nombre': None, 'nif_cif': None, 'direccion': None},
            'renting': {'es_renting': False, 'arrendador': None, 'arrendatario': None},
            'datos_vehiculo': {
                'tipo_vehiculo': None,
                'marca': None,
                'modelo': None,
                'fecha_matriculacion': None,
                'masa_maxima_autorizada_kg': None
            },
            'seguro': {'compania': None, 'numero_poliza': None, 'fecha_efecto': None},
            'combustible': 'Desconocido',
            'historial_titulares': [],
            'bajas_post_2023': [],
            'inspecciones_tecnicas': [],
            'lecturas_cuentakilometros': []
        }
        
        for field, default in required_fields.items():
            if field not in data:
                data[field] = default
        
        return data
    
    def _empty_result(self, error: str = None) -> Dict[str, Any]:
        """Return empty result structure"""
        return {
            'matricula': None,
            'bastidor': None,
            'titular_actual': {'nombre': None, 'nif_cif': None, 'direccion': None},
            'renting': {'es_renting': False, 'arrendador': None, 'arrendatario': None},
            'datos_vehiculo': {
                'tipo_vehiculo': None,
                'marca': None,
                'modelo': None,
                'fecha_matriculacion': None,
                'masa_maxima_autorizada_kg': None
            },
            'seguro': {'compania': None, 'numero_poliza': None, 'fecha_efecto': None},
            'combustible': 'Desconocido',
            'historial_titulares': [],
            'bajas_post_2023': [],
            'inspecciones_tecnicas': [],
            'lecturas_cuentakilometros': [],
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
