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
        # Use gemini-2.5-flash (latest stable) for best performance and rate limits
        self.model = genai.GenerativeModel('gemini-2.5-flash')
    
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
            # Upload PDF to Gemini
            pdf_file = genai.upload_file(
                path=pdf_path_or_bytes if isinstance(pdf_path_or_bytes, str) else None,
                mime_type="application/pdf",
                display_name="ITV_Report"
            )
            
            # Generate response with JSON mode
            response = self.model.generate_content(
                [prompt, pdf_file],
                generation_config=genai.GenerationConfig(
                    response_mime_type="application/json",
                    temperature=0.1  # Low temperature for consistent extraction
                )
            )
            
            # Parse JSON response
            extracted_data = json.loads(response.text)
            
            # Validate and normalize data
            return self._normalize_extracted_data(extracted_data)
            
        except Exception as e:
            print(f"❌ Gemini extraction error: {e}", file=sys.stderr)
            return self._empty_result(error=str(e))
    
    def _build_extraction_prompt(self) -> str:
        """Build structured prompt for ITV data extraction"""
        return """
Eres un experto en análisis de informes de ITV (Inspección Técnica de Vehículos) españoles.

Extrae TODOS los datos del informe ITV en formato JSON estructurado.

**CAMPOS OBLIGATORIOS:**

1. **matricula**: Matrícula del vehículo (formato: 9638KSG)
2. **bastidor**: Número de bastidor/VIN (17 caracteres)
3. **marca**: Marca del vehículo
4. **modelo**: Modelo del vehículo
5. **titular**: Nombre completo del titular/propietario actual (IMPORTANTE: buscar en "Filiación" o "Titular" o "DATOS DEL TITULAR")
6. **cif**: CIF o NIF del titular
7. **renting**: "Sí" o "No"
8. **arrendatario**: Nombre del arrendatario (si renting = Sí)
9. **periodoArrendamiento**: Periodo de arrendamiento (si aplicable)
10. **tipoVehiculo**: Tipo de vehículo
11. **mma**: Masa Máxima Autorizada en kg

**HISTORIAL DE TITULARES:**
12. **historialTitulares**: Array de objetos con:
    - fecha: DD/MM/YYYY
    - titular: Nombre del titular

**HISTORIAL DE BAJAS:**
13. **bajas**: Array de objetos con:
    - fechaInicio: DD/MM/YYYY
    - fechaFin: DD/MM/YYYY o "actual"

**INSPECCIONES ITV (MUY IMPORTANTE):**
14. **inspecciones**: Array de TODAS las inspecciones, ordenadas de MÁS RECIENTE a MÁS ANTIGUA, cada una con:
    - fecha: DD/MM/YYYY (fecha de inspección)
    - kilometros: Número entero (sin puntos)
    - resultado: "Favorable", "Favorable con defectos", "Desfavorable", "Negativa"
    - estacion: Código de estación
    - defectos: Descripción de defectos (opcional)

**FORMATO DE SALIDA JSON:**
```json
{
  "matricula": "9638KSG",
  "bastidor": "...",
  "marca": "...",
  "modelo": "...",
  "titular": "ARRIVA GALICIA SL",
  "cif": "...",
  "renting": "No",
  "arrendatario": null,
  "periodoArrendamiento": null,
  "tipoVehiculo": "...",
  "mma": 0,
  "historialTitulares": [
    {"fecha": "DD/MM/YYYY", "titular": "..."}
  ],
  "bajas": [],
  "inspecciones": [
    {
      "fecha": "14/04/2025",
      "kilometros": 460147,
      "resultado": "Favorable",
      "estacion": "15013",
      "defectos": null
    }
  ]
}
```

**INSTRUCCIONES CRÍTICAS:**
- Si un campo no existe en el PDF, usa `null`
- Extrae TODAS las inspecciones ITV (puede haber 10-20)
- Ordena inspecciones de más reciente a más antigua
- Los kilómetros deben ser números enteros (sin puntos ni comas)
- Mantén el formato exacto de fechas: DD/MM/YYYY
- El campo "titular" es CRÍTICO - búscalo en la sección "DATOS DEL TITULAR" o "Filiación"

Extrae toda la información del PDF ahora:
"""
    
    def _normalize_extracted_data(self, data: Dict[str, Any]) -> Dict[str, Any]:
        """Normalize and validate extracted data"""
        
        # Ensure inspecciones is sorted newest first
        if 'inspecciones' in data and data['inspecciones']:
            from datetime import datetime
            try:
                data['inspecciones'].sort(
                    key=lambda x: datetime.strptime(x['fecha'], '%d/%m/%Y'),
                    reverse=True
                )
            except:
                pass  # Keep original order if date parsing fails
        
        # Ensure required fields exist
        required_fields = [
            'matricula', 'titular', 'cif', 'renting', 
            'historialTitulares', 'bajas', 'inspecciones'
        ]
        
        for field in required_fields:
            if field not in data:
                data[field] = None if field != 'inspecciones' else []
        
        return data
    
    def _empty_result(self, error: str = None) -> Dict[str, Any]:
        """Return empty result structure"""
        return {
            'matricula': None,
            'bastidor': None,
            'marca': None,
            'modelo': None,
            'titular': None,
            'cif': None,
            'renting': None,
            'arrendatario': None,
            'periodoArrendamiento': None,
            'tipoVehiculo': None,
            'mma': None,
            'historialTitulares': [],
            'bajas': [],
            'inspecciones': [],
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
