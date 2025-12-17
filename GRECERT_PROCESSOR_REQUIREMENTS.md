# Grecert Processor Backend Endpoint - Requirements Specification

## Overview
The Grecert Processor is a backend API endpoint designed to retrieve ALL vehicle inspection leads from the database for processing and management by Grecert administrators. This is separate from the customer-facing dashboard which shows only user-specific leads.

---

## Endpoint Specification

### Route
```
GET /api/processor/all-leads
```

### Purpose
Retrieve all leads (vehicle inspection reports) from the database without user filtering, specifically for Grecert processor dashboard consumption.

### Authentication
- **NOT REQUIRED** in current implementation
- Future enhancement: Add API key or admin token authentication

---

## Technical Requirements

### 1. Infrastructure Components

#### Database Support (Multi-Database)
The endpoint must support three database backends with automatic fallback:

1. **Firebase Firestore** (Priority 1)
   - Service account key: `firebase-key.json`
   - Collection: `leads`
   - Uses Firebase Admin SDK
   
2. **MongoDB** (Priority 2 - Currently Active)
   - **Connection String**: `mongodb://fireuser:550kujwXcIl0Z2eZ7exLQAMcyVJD38BzfrLnSrZKQjo0lZO6@345e34bc-0607-44e9-9083-6ccebc9ca213.europe-west4.firestore.goog:443/cae-express-tra020?loadBalanced=true&tls=true&authMechanism=SCRAM-SHA-256&retryWrites=false`
   - **Database**: `cae-express-tra020`
   - **Collection**: `leads`
   - **Connection Pool**: 50 max connections, 5 min connections
   - **Timeouts**: 2s server selection, 1s socket, 2s connection
   - **Special**: Uses Firestore MongoDB API (no retryWrites)

3. **In-Memory Storage** (Fallback for testing)
   - Uses Python list: `IN_MEMORY_LEADS`
   - Data lost on restart
   - For development/testing only

#### Redis Session/Cache Storage (Optional)
- **Host**: `redis-17420.c328.europe-west3-1.gce.cloud.redislabs.com`
- **Port**: 17420
- **Password**: `YoLBrJtvHMaJpPBWTOAE93OYCr7mtybr`
- **Database**: 0
- **Connection Pool**: 50 connections
- **Purpose**: Session management (30-day expiry), fleet totals cache (5-min expiry)

---

### 2. Data Model Schema

Each lead document contains comprehensive vehicle and inspection data:

#### Core Lead Fields
```json
{
  "id": "string (auto-generated)",
  "email": "string (user email - REQUIRED)",
  "name": "string (user name)",
  "auth_method": "google | email",
  "status": "new | processing | contacted | closed",
  "created_at": "ISO datetime string",
  "updated_at": "ISO datetime string",
  "vehicle_data": { /* See Vehicle Data Schema */ },
  "caeCalculation": { /* See CAE Calculation Schema */ }
}
```

#### Vehicle Data Schema (vehicle_data)
Extracted from DGT/ITV PDF reports using Gemini 2.5 Pro:

```json
{
  "identificacion_documento": {
    "codigo_seguro_verificacion": "string",
    "fecha_hora_documento": "YYYY-MM-DDTHH:MM:SS",
    "canal_emision": "string",
    "modelo_documento": "string",
    "expediente": "string",
    "solicitante": "string"
  },
  
  "vehiculo": {
    "matricula": "string (UPPERCASE, REQUIRED)",
    "bastidor": "string (VIN, 17 chars)",
    "marca": "string",
    "modelo": "string",
    "tipo_vehiculo": "string",
    "servicio": "string",
    "fecha_matriculacion": "YYYY-MM-DD",
    "fecha_primera_matriculacion": "YYYY-MM-DD or null",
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
    "nif_cif": "string or empty",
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
        "fecha_inicio": "YYYY-MM-DD",
        "fecha_fin": "YYYY-MM-DD or null"
      }
    ]
  },
  
  "historial_titulares": [
    {
      "nombre": "string",
      "fecha_inicio": "YYYY-MM-DD",
      "fecha_fin": "YYYY-MM-DD or null"
    }
  ],
  
  "estado_administrativo": {
    "vehiculo_con_cargas": "boolean",
    "cargas_gravamenes": [
      {
        "concepto": "string",
        "fecha": "YYYY-MM-DD or null",
        "autoridad": "string or null"
      }
    ],
    "bajas": [
      {
        "fecha": "YYYY-MM-DD",
        "tipo": "string",
        "motivo": "string"
      }
    ],
    "campanas_seguridad_pendientes": "boolean"
  },
  
  "seguro": {
    "vehiculo_asegurado": "boolean",
    "aseguradora": "string or empty",
    "numero_poliza": "string or empty",
    "fecha_efecto": "YYYY-MM-DD or null"
  },
  
  "itv": {
    "vigente": "boolean",
    "fecha_caducidad": "YYYY-MM-DD or null",
    "historial_inspecciones": [
      {
        "fecha": "YYYY-MM-DD",
        "fecha_caducidad": "YYYY-MM-DD or null",
        "estacion_itv": "string or null",
        "resultado": "FAVORABLE | DESFAVORABLE | NEGATIVA",
        "kilometros": "number or null",
        "defectos": ["string (e.g., '10.03 GRAVE')"]
      }
    ]
  },
  
  "kilometraje": {
    "sin_historico": "boolean",
    "lecturas": [
      {
        "fecha": "YYYY-MM-DD",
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
      "fecha_alta": "YYYY-MM-DD",
      "elementos_afectados": "string",
      "referencia": "string"
    }
  ]
}
```

#### CAE Calculation Schema (caeCalculation)
**CRITICAL**: Field name is `caeCalculation` (NOT `cae_results`)

```json
{
  "eligible": "boolean",
  "eligibility_reasons": ["string"],
  "ineligibility_reasons": ["string"],
  "cae_value_eur": "number or null",
  "carrier_payout_eur": "number or null (90% of CAE value)",
  "tra020_lifetime": {
    "total_cae_eur": "number (sum of all years)",
    "total_carbon_kg": "number (sum of all years)",
    "years_data": [
      {
        "year": 2025,
        "cae_eur": "number",
        "carbon_kg": "number"
      }
    ]
  }
}
```

---

### 3. Response Format

#### Success Response (200 OK)
```json
{
  "success": true,
  "count": 150,
  "leads": [ /* array of lead objects */ ],
  "database": "mongodb | firestore | memory"
}
```

#### Error Response (500 Internal Server Error)
```json
{
  "success": false,
  "error": "Error message string",
  "leads": []
}
```

---

### 4. Data Processing Rules

#### Sorting
- Leads are sorted by `created_at` descending (newest first)

#### Field Transformations
1. **MongoDB-specific**:
   - Convert `_id` ObjectId to string as `id`
   - Remove `_id` field after conversion
   - Convert datetime objects to ISO format strings

2. **Firestore-specific**:
   - Use document ID as `id` field
   - Convert Firestore timestamps to ISO format strings

3. **Memory-specific**:
   - Return copies of lead objects (prevent modification)

---

### 5. Performance & Scalability

#### Connection Pooling
- **MongoDB**: 50 max connections, 5 min idle connections
- **Redis**: 50 max connections with health checks every 30s

#### Circuit Breaker Pattern
- **Threshold**: 10 consecutive failures open circuit
- **Timeout**: 30 seconds before retry
- **States**: closed (normal) → open (failing) → half-open (testing)

#### Rate Limiting
- **Limit**: 100 requests per minute per IP address
- **Window**: 60 seconds rolling window
- **Response**: 429 Too Many Requests with error message

#### Timeouts
- **MongoDB**: 1s socket timeout, 2s connection timeout
- **Redis**: 1s operation timeout, 2s connection timeout

---

### 6. Error Handling

The endpoint implements comprehensive error handling:

1. **Database Connection Failures**
   - Automatic fallback to in-memory storage
   - Circuit breaker prevents cascade failures
   - Detailed error logging with stack traces

2. **Query Errors**
   - Try-except wrapper around all database operations
   - Return empty leads array with error message
   - Log full traceback for debugging

3. **Data Serialization**
   - Handle ObjectId to string conversion
   - Handle datetime to ISO string conversion
   - Handle missing fields gracefully

---

### 7. Security Considerations

#### Current State
- **No authentication** on processor endpoint
- **CORS enabled** with credentials support
- **Rate limiting** prevents abuse

#### Recommended Enhancements
1. Add API key authentication header
2. Implement admin role verification
3. Add IP whitelist for processor access
4. Log all processor endpoint access
5. Add request/response auditing

---

### 8. Logging & Monitoring

#### Console Logging
```python
print(f"✅ Processor: Retrieved {len(leads)} total leads from {DB_TYPE}")
```

#### Error Logging
```python
print(f"❌ Error retrieving all leads for processor: {e}")
traceback.print_exc()
```

#### Health Check Endpoint
```
GET /health
```
Returns:
- Database connection status
- Circuit breaker states
- Connection pool sizes
- Rate limiting configuration

---

### 9. Dependencies

#### Python Packages
```
flask==latest
flask-cors==latest
pymongo==latest
redis==latest
firebase-admin==latest (optional)
google-generativeai==latest
```

#### Environment Variables
```bash
# Database
MONGODB_URI=mongodb://fireuser:...@345e34bc-0607-44e9-9083-6ccebc9ca213.europe-west4.firestore.goog:443/cae-express-tra020?...
MONGODB_DB=cae-express-tra020

# Redis (optional)
REDIS_HOST=redis-17420.c328.europe-west3-1.gce.cloud.redislabs.com
REDIS_PORT=17420
REDIS_PASSWORD=YoLBrJtvHMaJpPBWTOAE93OYCr7mtybr
REDIS_USERNAME=default
REDIS_DB=0

# Firebase (optional)
FIREBASE_KEY_PATH=/path/to/firebase-key.json

# Gemini API (for PDF extraction)
GEMINI_API_KEY=your_api_key_here
GEMINI_MODEL=gemini-2.5-pro

# Security
SECRET_KEY=random_secret_key_32_bytes
```

---

### 10. Example Usage

#### Request
```bash
curl -X GET http://localhost:5061/api/processor/all-leads
```

#### Response Sample
```json
{
  "success": true,
  "count": 2,
  "database": "mongodb",
  "leads": [
    {
      "id": "507f1f77bcf86cd799439011",
      "email": "user@example.com",
      "name": "John Doe",
      "auth_method": "google",
      "status": "new",
      "created_at": "2025-12-17T10:30:00.000Z",
      "updated_at": "2025-12-17T10:30:00.000Z",
      "vehicle_data": {
        "vehiculo": {
          "matricula": "1234ABC",
          "marca": "MERCEDES-BENZ",
          "modelo": "ACTROS",
          "tipo_vehiculo": "CAMION RIGIDO",
          "masa_maxima_autorizada_kg": 26000
        },
        "titular_actual": {
          "nombre": "TRANSPORTES SA",
          "tipo_persona": "Juridica",
          "nif_cif": "B12345678"
        },
        "itv": {
          "vigente": true,
          "historial_inspecciones": [
            {
              "fecha": "2025-11-15",
              "resultado": "FAVORABLE",
              "kilometros": 125000
            }
          ]
        }
      },
      "caeCalculation": {
        "eligible": true,
        "cae_value_eur": 280,
        "carrier_payout_eur": 252,
        "tra020_lifetime": {
          "total_cae_eur": 1680,
          "total_carbon_kg": 150000
        }
      }
    }
  ]
}
```

---

### 11. Related Endpoints

The backend also provides these complementary endpoints:

1. **`POST /api/extract-pdf`** - Extract data from ITV PDF using Gemini
2. **`POST /api/save-lead`** - Save lead to database
3. **`GET /api/leads`** - Get user-specific leads (filtered by email)
4. **`GET /api/user-leads/<email>`** - Get leads for specific user
5. **`PUT /api/leads/<lead_id>/status`** - Update lead status
6. **`POST /api/upload`** - Upload PDF and save to database (combined)
7. **`GET /health`** - Health check and status

---

### 12. Future Enhancements

1. **Pagination**: Add `limit` and `offset` query parameters
2. **Filtering**: Add query parameters for status, date range, eligibility
3. **Sorting**: Add configurable sort fields
4. **Search**: Add full-text search on vehicle data
5. **Export**: Add CSV/Excel export functionality
6. **Analytics**: Add aggregate statistics endpoint
7. **Authentication**: Implement API key or JWT authentication
8. **Webhooks**: Notify external systems on new leads

---

## Summary

The Grecert Processor endpoint (`/api/processor/all-leads`) is a critical backend API that:

✅ Retrieves ALL vehicle inspection leads without user filtering  
✅ Supports multiple database backends (MongoDB, Firestore, Memory)  
✅ Returns comprehensive vehicle and CAE calculation data  
✅ Implements production-grade error handling and resilience  
✅ Provides detailed logging for monitoring and debugging  
✅ Scales to handle thousands of concurrent requests  
✅ Currently uses MongoDB (Firestore API) with 50-connection pool  

**Key Field Names to Remember**:
- Use `caeCalculation` (NOT `cae_results`) for CAE data
- Use `vehicle_data` for extracted DGT/ITV information
- MongoDB `_id` is converted to `id` string in response
