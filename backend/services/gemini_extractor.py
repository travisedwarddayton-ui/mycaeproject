"""
Gemini 2.5 Pro PDF Extraction Service
Extracts 200+ fields from Spanish DGT/ITV vehicle reports
"""
import os
import google.generativeai as genai
from typing import Dict, Any, Optional
import json
import traceback
import base64

# Monkey-patch requests to use 5-minute timeout
import requests.adapters
import urllib3.util.retry

original_send = requests.adapters.HTTPAdapter.send

def patched_send(self, request, **kwargs):
    """Patch HTTPAdapter.send to enforce 5-minute timeout"""
    if 'timeout' not in kwargs or kwargs['timeout'] is None:
        kwargs['timeout'] = 300  # 5 minutes
    elif isinstance(kwargs['timeout'], tuple):
        # If tuple (connect, read), set read to 300
        kwargs['timeout'] = (kwargs['timeout'][0], 300)
    else:
        # Single timeout value, use 300
        kwargs['timeout'] = 300
    return original_send(self, request, **kwargs)

requests.adapters.HTTPAdapter.send = patched_send


class GeminiExtractor:
    """Gemini AI-powered PDF extractor for ITV vehicle reports"""
    
    def __init__(self):
        api_key = os.environ.get('GEMINI_API_KEY')
        if not api_key:
            raise ValueError("GEMINI_API_KEY environment variable not set")
        
        model_name = os.environ.get('GEMINI_MODEL', 'gemini-2.5-pro')
        
        # Configure Gemini API
        # Timeout is set via monkey-patched requests.adapters.HTTPAdapter
        genai.configure(api_key=api_key, transport='rest')
        self.model = genai.GenerativeModel(model_name)
        
        print(f"✅ Gemini extractor initialized: {model_name} (timeout: 5min via requests patch)")
    
    def extract_itv_data(self, pdf_bytes: bytes, filename: Optional[str] = None) -> Dict[str, Any]:
        """
        Extract all vehicle data from ITV PDF using Gemini 2.5 Pro
        
        Args:
            pdf_bytes: PDF file content as bytes
            filename: Optional filename for logging
            
        Returns:
            Dict containing:
                - All 12 top-level vehicle data sections
                - Comprehensive historical data (ITV, ownership, renting, etc.)
                - Dates in YYYY-MM-DD format
                - Vehicle registration in uppercase
        """
        try:
            print(f"\n📄 Extracting ITV data from: {filename or 'uploaded PDF'}")
            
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
            
            text = text.strip()
            
            # Parse JSON
            vehicle_data = json.loads(text)
            
            # Validate critical fields are present
            required_keys = [
                'identificacion_documento',
                'vehiculo',
                'titular_actual',
                'itv',
                'kilometraje',
                'combustible_y_emisiones'
            ]
            
            missing_keys = [key for key in required_keys if key not in vehicle_data]
            if missing_keys:
                raise ValueError(f"Missing required keys in extraction: {missing_keys}")
            
            print(f"✅ Successfully extracted vehicle data for: {vehicle_data.get('vehiculo', {}).get('matricula', 'UNKNOWN')}")
            
            return vehicle_data
            
        except json.JSONDecodeError as e:
            print(f"❌ JSON parsing error: {str(e)}")
            print(f"Raw response text: {text[:500] if 'text' in locals() else 'No response'}")
            raise ValueError(f"Failed to parse Gemini response as JSON: {str(e)}")
        except Exception as e:
            print(f"❌ Extraction error: {str(e)}")
            print(traceback.format_exc())
            raise
    
    def _get_extraction_prompt(self) -> str:
        """
        Get comprehensive extraction prompt for Spanish DGT/ITV vehicle reports
        Instructs Gemini to extract ALL fields with proper formatting
        """
        return """
You are extracting data from a Spanish DGT (Dirección General de Tráfico) vehicle report (Informe de Vehículo).

Extract ALL information into a structured JSON with the following keys:

1. identificacion_documento:
   - modelo_documento (e.g., "MODELO INTEVE V3.0")
   - fecha_emision (YYYY-MM-DD format)
   - hora_emision (HH:MM:SS format)
   - canal_emision (e.g., "INTERNET", "PRESENCIAL")

2. vehiculo:
   - matricula (UPPERCASE, e.g., "1234ABC")
   - marca (e.g., "SEAT", "VOLKSWAGEN")
   - modelo (complete model name)
   - bastidor (VIN/chassis number)
   - fecha_primera_matriculacion (YYYY-MM-DD)
   - fecha_matriculacion_actual (YYYY-MM-DD)
   - tipo_vehiculo (e.g., "TURISMO")
   - domicilio_vehiculo (complete address where vehicle is registered)

3. titular_actual:
   - nombre (owner name - person or company)
   - nif_cif (tax ID)
   - direccion (complete address)
   - cotitulares (array of co-owners, each with: nombre, nif_cif, direccion)

4. renting_arrendamiento:
   - en_renting (boolean: true if currently rented)
   - arrendador (lessor/owner company name)
   - arrendatario (lessee/renter company name - the current user of the vehicle)
   - fecha_inicio (YYYY-MM-DD)
   - fecha_fin (YYYY-MM-DD or null if ongoing)
   - historial_arrendatarios (array of all renting periods, each with: arrendatario, fecha_inicio, fecha_fin)

5. historial_titulares:
   - Array of all previous owners, each with:
     - nombre, nif_cif, fecha_inicio, fecha_fin, tipo_cambio

6. estado_administrativo:
   - vehiculo_con_cargas (boolean)
   - cargas_gravamenes (array: tipo, fecha_inicio, entidad)
   - campaigns_pendientes (boolean: pending safety campaigns)
   - bajas (array of deregistrations: fecha, motivo, tipo)

7. seguro:
   - aseguradora (insurance company name)
   - numero_poliza (policy number)
   - fecha_efecto (YYYY-MM-DD)

8. itv:
   - fecha_matriculacion (YYYY-MM-DD)
   - vigencia_itv (YYYY-MM-DD - next ITV due date)
   - resultado_ultima_inspeccion (e.g., "FAVORABLE", "DESFAVORABLE")
   - historial_inspecciones (array, each with: fecha_inspeccion, resultado, kilometros, estacion_itv, num_defectos)

9. kilometraje:
   - sin_historico (boolean: true if no odometer data available)
   - lecturas (array: fecha, kilometros, origen - e.g., "ITV")

10. combustible_y_emisiones:
    - combustible (e.g., "GASOLINA", "DIESEL", "ELECTRICO")
    - emisiones_co2 (number, g/km)
    - distintivo_ambiental (e.g., "CERO", "ECO", "C", "B")
    - normativa_euro (e.g., "EURO 6", "EURO 5")
    - categoria_vehiculo_electrico (if applicable)

11. informacion_tecnica:
    - cilindrada_cc (engine displacement in cc)
    - potencia_kw (power in kW)
    - potencia_fiscal (tax horsepower)
    - masa_max_tecnica_admisible_kg (MMTA)
    - tara_kg (empty weight)
    - num_plazas (number of seats)
    - longitud_mm, anchura_mm, altura_mm (dimensions)

12. rellamadas:
    - Array of safety recalls/campaigns:
      - descripcion, fecha, estado

CRITICAL EXTRACTION REQUIREMENTS:
- Extract ALL historical data (inspections, ownership changes, renting periods, deregistrations, odometer readings)
- Use YYYY-MM-DD format for ALL dates
- Vehicle registration (matricula) must be UPPERCASE
- If a field has no data, use null (not empty string)
- For arrays, if no data exists, use empty array []
- Numbers should be numeric types (not strings)
- Booleans should be true/false (not strings)

Return ONLY the JSON object, no additional text.
"""

# Singleton instance
_extractor_instance = None

def get_extractor() -> GeminiExtractor:
    """Get or create singleton GeminiExtractor instance"""
    global _extractor_instance
    if _extractor_instance is None:
        _extractor_instance = GeminiExtractor()
    return _extractor_instance
