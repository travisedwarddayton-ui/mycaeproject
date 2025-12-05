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
        """Build generalized prompt for ALL DGT PDF formats"""
        return """
Eres un experto en análisis de documentos DGT (Dirección General de Tráfico) españoles.

Tu tarea: extraer datos de vehículos de CUALQUIER tipo de documento DGT/ITV en formato JSON estructurado.

**TIPOS DE DOCUMENTOS SOPORTADOS:**
- Informes de ITV completos (con secciones detalladas)
- Tablas resumen de ITV (con columnas: Matrícula, Fecha penúltima, Lectura km, etc.)
- Informes de historial de vehículo DGT
- Cualquier documento que contenga datos de inspecciones técnicas

**ESQUEMA JSON DE SALIDA:**
```json
{
  "matricula": "string",
  "bastidor": "string|null",
  "marca": "string|null",
  "modelo": "string|null",
  "titular": "string|null",
  "cif": "string|null",
  "renting": "Sí|No|null",
  "arrendatario": "string|null",
  "periodoArrendamiento": "string|null",
  "tipoVehiculo": "string|null",
  "mma": number|null,
  "historialTitulares": [
    {"fecha": "DD/MM/YYYY", "titular": "string"}
  ],
  "bajas": [
    {"desde": "DD/MM/YYYY", "hasta": "DD/MM/YYYY|actual"}
  ],
  "inspecciones": [
    {
      "fecha": "DD/MM/YYYY",
      "kilometros": number,
      "resultado": "string",
      "estacion": "string|null",
      "defectos": "string|null"
    }
  ]
}
```

**INSTRUCCIONES DE EXTRACCIÓN:**

1. **Matrícula**: Busca en cualquier columna/campo que contenga "Matrícula", "Matricu", o códigos como "0128KGB", "G540MPS"

2. **Datos del vehículo** (bastidor, marca, modelo, tipoVehiculo, mma):
   - Extrae si están disponibles en el documento
   - Si no existen, usa `null`

3. **Titular/Propietario**:
   - Busca en: "Titular", "Filiación", "DATOS DEL TITULAR", "Propietario"
   - Si el documento es una tabla sin esta info, usa `null`

4. **CIF/NIF**:
   - Formato: letra + 8 dígitos (ej: B12345678)
   - Si no existe, usa `null`

5. **Renting**:
   - Valores: "Sí", "No", o `null` si no se menciona

6. **Historial de Titulares**:
   - Extrae si hay sección "Historial de Titulares" o similar
   - Si no existe, devuelve array vacío: `[]`

7. **Bajas/Cancelaciones**:
   - Extrae períodos de baja del vehículo
   - Si no existe, devuelve array vacío: `[]`

8. **Inspecciones ITV** (CRÍTICO):
   - **Tabla resumen**: Si ves columnas como "Fecha penúltima", "Lectura km penúltima", "Fecha última", "Lectura km última":
     * Crea DOS registros de inspección por cada fila:
       - Inspección penúltima: {"fecha": "Fecha penúltima", "kilometros": "Lectura km penúltima"}
       - Inspección última: {"fecha": "Fecha última", "kilometros": "Lectura km última"}
     * Usa "resultado": "Favorable" si no se especifica otro resultado
     * Estación y defectos pueden ser `null`
   
   - **Informe completo**: Extrae TODAS las filas del historial de inspecciones
     * Fecha, kilómetros, resultado, estación, defectos
   
   - **Ordenamiento**: Ordena de MÁS RECIENTE a MÁS ANTIGUA
   - **Kilómetros**: Convierte a número entero (sin puntos, comas, ni separadores)

**REGLAS DE NORMALIZACIÓN:**
- Fechas siempre en formato: DD/MM/YYYY
- Kilómetros siempre como números enteros: 460147 (no "460.147" ni "460,147")
- Resultado de ITV: "Favorable", "Favorable con defectos", "Desfavorable", "Negativa"
- Si un campo no existe o no está claro, usa `null` (no inventes datos)

**EJEMPLO DE TABLA RESUMEN:**
Si ves una tabla con estas columnas:
```
Matrícula | Fecha penúltima | Lectura km penúltima | Fecha última | Lectura km última
0128KGB   | 11/12/2023     | 573.881             | 02/12/2024   | 615.070
```

Genera este JSON:
```json
{
  "matricula": "0128KGB",
  "bastidor": null,
  "marca": null,
  "modelo": null,
  "titular": null,
  "cif": null,
  "renting": null,
  "arrendatario": null,
  "periodoArrendamiento": null,
  "tipoVehiculo": null,
  "mma": null,
  "historialTitulares": [],
  "bajas": [],
  "inspecciones": [
    {
      "fecha": "02/12/2024",
      "kilometros": 615070,
      "resultado": "Favorable",
      "estacion": null,
      "defectos": null
    },
    {
      "fecha": "11/12/2023",
      "kilometros": 573881,
      "resultado": "Favorable",
      "estacion": null,
      "defectos": null
    }
  ]
}
```

**AHORA EXTRAE LOS DATOS DEL DOCUMENTO PROPORCIONADO:**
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
