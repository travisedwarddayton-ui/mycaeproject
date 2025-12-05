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
  
  "titular_actual": "string|null",
  "cif_nif_titular": "string|null",
  "cotitulares": [],
  
  "renting": false,
  "arrendatario": "string|null",
  "periodo_arrendamiento_inicio": "DD/MM/YYYY|null",
  "periodo_arrendamiento_fin": "DD/MM/YYYY|null",
  
  "tipo_vehiculo": "string|null",
  "servicio": "string|null",
  "marca": "string|null",
  "modelo": "string|null",
  "fecha_matriculacion": "DD/MM/YYYY|null",
  "masa_maxima_autorizada_kg": number|null,
  
  "asegurado": true|false|null,
  "aseguradora": "string|null",
  
  "historial_titulares": [
    {
      "fecha_inicio": "DD/MM/YYYY",
      "fecha_fin": "DD/MM/YYYY|null",
      "tipo": "Empresa|Particular",
      "titular": "string|null"
    }
  ],
  
  "bajas_post_2023": [
    {
      "fecha_inicio": "DD/MM/YYYY",
      "fecha_fin": "DD/MM/YYYY|actual|null"
    }
  ],
  
  "inspecciones_tecnicas": [
    {
      "fecha_itv": "DD/MM/YYYY",
      "fecha_caducidad": "DD/MM/YYYY|null",
      "resultado": "string",
      "kilometros": number,
      "estacion": "string|null"
    }
  ],
  
  "lecturas_cuentakilometros_ordenadas_desc": [
    {
      "fecha": "DD/MM/YYYY",
      "km": number,
      "responsable": "string"
    }
  ]
}
```

**INSTRUCCIONES DE EXTRACCIÓN:**

1. **Matrícula**: Busca en cualquier columna/campo que contenga "Matrícula", "Matricu", o códigos como "9887HPL", "0128KGB"

2. **Bastidor/VIN**: Número de chasis del vehículo (ej: "ZGA7B2T0000004071")

3. **Titular Actual y CIF/NIF**:
   - `titular_actual`: Busca en "Titular", "Filiación", "DATOS DEL TITULAR", "Propietario"
   - `cif_nif_titular`: Formato letra + 8 dígitos (ej: B12345678)
   - `cotitulares`: Array de cotitulares si existen (vacío [] si no hay)

4. **Renting**:
   - `renting`: Boolean true/false (no strings)
   - `arrendatario`: Nombre de la empresa/persona que tiene el vehículo en renting
   - `periodo_arrendamiento_inicio` y `periodo_arrendamiento_fin`: Fechas en formato DD/MM/YYYY
   - Si no hay renting: renting=false, arrendatario=null, periodos=null

5. **Datos del Vehículo**:
   - `tipo_vehiculo`: "AUTOBUS", "TURISMO", "FURGONETA", etc.
   - `servicio`: "PUBL-SIN ESPECIFICAR", "PRIVADO", etc.
   - `marca` y `modelo`: Marca y modelo del vehículo
   - `fecha_matriculacion`: Primera fecha de matriculación (DD/MM/YYYY)
   - `masa_maxima_autorizada_kg`: MMA en kilogramos (número entero)

6. **Seguro**:
   - `asegurado`: Boolean true/false según si tiene seguro vigente
   - `aseguradora`: Nombre de la compañía aseguradora

7. **Historial de Titulares**:
   - Array ordenado de MÁS RECIENTE a MÁS ANTIGUO
   - Cada entrada: fecha_inicio, fecha_fin (null si es actual), tipo ("Empresa"/"Particular"), titular
   - Si no existe historial, devuelve array vacío []

8. **Bajas Post-2023**:
   - Solo incluir bajas/cancelaciones desde 01/01/2023 en adelante
   - fecha_inicio, fecha_fin ("actual" si sigue de baja, null si no está claro)
   - Si no hay bajas post-2023, devuelve array vacío []

9. **Inspecciones Técnicas** (CRÍTICO):
   - Array ordenado de MÁS RECIENTE a MÁS ANTIGUA
   - **SOLO incluir inspecciones ITV reales (NO la fecha de matriculación)**
   - Cada inspección debe tener:
     * `fecha_itv`: Fecha de la inspección (DD/MM/YYYY)
     * `fecha_caducidad`: Fecha de caducidad de la ITV (DD/MM/YYYY o null)
     * `resultado`: "FAVORABLE", "FAVORABLE CON", "DESFAVORABLE", "NEGATIVA"
     * `kilometros`: Número entero sin separadores (REQUERIDO - si no hay km, NO incluyas la inspección)
     * `estacion`: Código de la estación ITV (ej: "15013")
   
   - **IMPORTANTE**: 
     * NO incluir la fecha de matriculación como inspección ITV
     * Si una entrada no tiene kilómetros registrados, NO la incluyas
     * Solo inspecciones ITV reales con resultado y kilómetros válidos
   
   - **Tabla resumen**: Si ves columnas como "Fecha penúltima", "Lectura km penúltima", "Fecha última", "Lectura km última":
     * Crea DOS registros por fila (penúltima y última)

10. **Lecturas Cuentakilómetros**:
    - Array ordenado de MÁS RECIENTE a MÁS ANTIGUO
    - Cada entrada: fecha, km, responsable
    - Responsable: "Estación ITV - [código]", "Taller", "Titular", etc.
    - Debe coincidir con las inspecciones técnicas

**REGLAS DE NORMALIZACIÓN:**
- Fechas siempre en formato: DD/MM/YYYY
- Kilómetros siempre como números enteros: 806278 (no "806.278" ni "806,278")
- Booleanos: true/false (no "Sí"/"No" ni strings)
- Resultado de ITV: "FAVORABLE", "FAVORABLE CON", "DESFAVORABLE", "NEGATIVA"
- Si un campo no existe, usa `null` (no inventes datos)
- Arrays vacíos cuando no hay datos: []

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
  
  "titular_actual": null,
  "cif_nif_titular": null,
  "cotitulares": [],
  
  "renting": false,
  "arrendatario": null,
  "periodo_arrendamiento_inicio": null,
  "periodo_arrendamiento_fin": null,
  
  "tipo_vehiculo": null,
  "servicio": null,
  "marca": null,
  "modelo": null,
  "fecha_matriculacion": null,
  "masa_maxima_autorizada_kg": null,
  
  "asegurado": null,
  "aseguradora": null,
  
  "historial_titulares": [],
  "bajas_post_2023": [],
  
  "inspecciones_tecnicas": [
    {
      "fecha_itv": "02/12/2024",
      "fecha_caducidad": null,
      "resultado": "FAVORABLE",
      "kilometros": 615070,
      "estacion": null
    },
    {
      "fecha_itv": "11/12/2023",
      "fecha_caducidad": null,
      "resultado": "FAVORABLE",
      "kilometros": 573881,
      "estacion": null
    }
  ],
  
  "lecturas_cuentakilometros_ordenadas_desc": [
    {
      "fecha": "02/12/2024",
      "km": 615070,
      "responsable": "Estación ITV - Desconocida"
    },
    {
      "fecha": "11/12/2023",
      "km": 573881,
      "responsable": "Estación ITV - Desconocida"
    }
  ]
}
```

**AHORA EXTRAE LOS DATOS DEL DOCUMENTO PROPORCIONADO:**
"""
    
    def _normalize_extracted_data(self, data: Dict[str, Any]) -> Dict[str, Any]:
        """Normalize and validate extracted data"""
        from datetime import datetime
        
        # Ensure inspecciones_tecnicas is sorted newest first
        if 'inspecciones_tecnicas' in data and data['inspecciones_tecnicas']:
            try:
                data['inspecciones_tecnicas'].sort(
                    key=lambda x: datetime.strptime(x['fecha_itv'], '%d/%m/%Y'),
                    reverse=True
                )
            except:
                pass  # Keep original order if date parsing fails
        
        # Ensure lecturas_cuentakilometros is sorted newest first
        if 'lecturas_cuentakilometros_ordenadas_desc' in data and data['lecturas_cuentakilometros_ordenadas_desc']:
            try:
                data['lecturas_cuentakilometros_ordenadas_desc'].sort(
                    key=lambda x: datetime.strptime(x['fecha'], '%d/%m/%Y'),
                    reverse=True
                )
            except:
                pass
        
        # Ensure historial_titulares is sorted newest first
        if 'historial_titulares' in data and data['historial_titulares']:
            try:
                data['historial_titulares'].sort(
                    key=lambda x: datetime.strptime(x['fecha_inicio'], '%d/%m/%Y'),
                    reverse=True
                )
            except:
                pass
        
        # Ensure required fields exist with correct defaults
        required_fields = {
            'matricula': None,
            'bastidor': None,
            'titular_actual': None,
            'cif_nif_titular': None,
            'cotitulares': [],
            'renting': False,
            'arrendatario': None,
            'periodo_arrendamiento_inicio': None,
            'periodo_arrendamiento_fin': None,
            'tipo_vehiculo': None,
            'servicio': None,
            'marca': None,
            'modelo': None,
            'fecha_matriculacion': None,
            'masa_maxima_autorizada_kg': None,
            'asegurado': None,
            'aseguradora': None,
            'historial_titulares': [],
            'bajas_post_2023': [],
            'inspecciones_tecnicas': [],
            'lecturas_cuentakilometros_ordenadas_desc': []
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
            'titular_actual': None,
            'cif_nif_titular': None,
            'cotitulares': [],
            'renting': False,
            'arrendatario': None,
            'periodo_arrendamiento_inicio': None,
            'periodo_arrendamiento_fin': None,
            'tipo_vehiculo': None,
            'servicio': None,
            'marca': None,
            'modelo': None,
            'fecha_matriculacion': None,
            'masa_maxima_autorizada_kg': None,
            'asegurado': None,
            'aseguradora': None,
            'historial_titulares': [],
            'bajas_post_2023': [],
            'inspecciones_tecnicas': [],
            'lecturas_cuentakilometros_ordenadas_desc': [],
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
