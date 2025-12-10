# 📡 API Endpoints Documentation

**Backend Server**: Port 5061  
**Proxy Server**: Port 5060 (forwards `/api/*` to backend)  
**Base URL**: `http://localhost:5061` (direct) or `http://localhost:5060` (via proxy)

---

## 🏥 Health & Status

### 1. Health Check
```
GET /health
```

**Description**: Check if backend is running and configured

**Response**:
```json
{
  "service": "CAE Express TRA020 - Gemini PDF Extractor",
  "status": "healthy",
  "gemini_configured": true,
  "database_connected": true,
  "database_type": "mongodb",
  "redis": {
    "connected": true,
    "circuit_state": "closed",
    "failures": 0
  },
  "mongodb": {
    "connected": true,
    "circuit_state": "closed",
    "failures": 0
  },
  "connections": {
    "mongodb_pool_size": 50,
    "redis_pool_size": 50
  },
  "rate_limiting": {
    "enabled": true,
    "max_requests_per_minute": 100
  }
}
```

---

## 📄 PDF Extraction (Gemini AI)

### 2. Extract PDF (Single)
```
POST /api/extract-pdf
Content-Type: multipart/form-data
```

**Description**: Extract vehicle data from DGT PDF using Gemini AI

**Request Body**:
- `pdfs`: PDF file(s) (multipart/form-data)

**Response**:
```json
{
  "success": 2,
  "failed": 0,
  "results": [
    {
      "success": true,
      "vehicle_data": {
        "matricula": "7010MLK",
        "tipo": "CAMION FRIGORRED",
        "fecha_matriculacion": "2023-08-18 00:00:00.000"
      },
      "cae_results": {
        "TRA050": {
          "eligible": true,
          "cae_anual": 1889,
          "cae_total": 13817,
          "eur_anual_min": 109552,
          "eur_anual_max": 135996
        }
      }
    }
  ]
}
```

**Status**: ✅ Working (Gemini API key configured)

---

### 3. Batch Extract PDFs
```
POST /api/batch-extract
Content-Type: multipart/form-data
```

**Description**: Extract multiple PDFs in batch

**Request Body**:
- `pdfs`: Multiple PDF files (multipart/form-data)

**Response**: Same as `/api/extract-pdf`

**Status**: ✅ Working

---

## 🔐 Authentication

### 4. Google OAuth Callback
```
POST /api/auth/google/callback
Content-Type: application/json
```

**Description**: Handle Google OAuth callback and create user session

**Request Body**:
```json
{
  "credential": "google-id-token",
  "user_info": {
    "email": "user@example.com",
    "name": "User Name",
    "picture": "https://..."
  }
}
```

**Response**:
```json
{
  "success": true,
  "session_token": "uuid-token",
  "user": {
    "uid": "firebase-uid",
    "email": "user@example.com",
    "name": "User Name"
  }
}
```

**Status**: ✅ Working (Firebase auth integration)

---

### 5. Get Session
```
GET /api/auth/session
Headers: Authorization: Bearer {session_token}
```

**Description**: Validate session token and get user info

**Response**:
```json
{
  "valid": true,
  "user": {
    "uid": "firebase-uid",
    "email": "user@example.com",
    "name": "User Name"
  }
}
```

**Status**: ✅ Working (Redis session storage)

---

## 📊 Leads Management (Customer-Facing)

### 6. Save Lead
```
POST /api/save-lead
Content-Type: application/json
```

**Description**: Save new vehicle lead to database

**Request Body**:
```json
{
  "email": "user@example.com",
  "name": "User Name",
  "phone": "+34123456789",
  "vehicle_data": {
    "matricula": "7010MLK",
    "tipo": "CAMION FRIGORRED",
    "fecha_matriculacion": "2023-08-18"
  },
  "cae_results": {
    "TRA050": {...}
  },
  "google_uid": "firebase-uid",
  "auth_method": "google"
}
```

**Response**:
```json
{
  "success": true,
  "lead_id": "mongodb-object-id",
  "message": "Lead saved successfully"
}
```

**Status**: ✅ Working (MongoDB storage)

---

### 7. Get All Leads
```
GET /api/leads/all
```

**Description**: Get all leads from database (admin use)

**Response**:
```json
{
  "success": true,
  "count": 7,
  "leads": [...]
}
```

**Status**: ✅ Working

---

### 8. Update Lead Status
```
PUT /api/leads/<lead_id>/status
Content-Type: application/json
```

**Description**: Update lead status

**Request Body**:
```json
{
  "status": "processing" | "completed" | "rejected"
}
```

**Response**:
```json
{
  "success": true,
  "message": "Lead status updated"
}
```

**Status**: ✅ Working

---

### 9. Get User Leads
```
GET /api/leads/user/<email>
```

**Description**: Get all leads for specific user (filtered by email)

**Example**: `/api/leads/user/travisedwarddayton@gmail.com`

**Response**:
```json
{
  "success": true,
  "count": 7,
  "leads": [
    {
      "id": "69372251bca24d1562acd2de",
      "email": "travisedwarddayton@gmail.com",
      "name": "Travis Dayton",
      "status": "new",
      "vehicle_data": {
        "matricula": "7010MLK",
        "tipo": "CAMION FRIGORRED",
        "fecha_matriculacion": "2023-08-18 00:00:00.000"
      },
      "cae_results": {
        "TRA050": {
          "eligible": true,
          "cae_anual": 1889,
          "cae_total": 13817,
          "eur_anual_min": 109552,
          "eur_anual_max": 135996,
          "ficha": "TRA050 - Renovación con vehículo eléctrico puro",
          "lifetime": 7,
          "standard_km_year": 53508
        }
      },
      "created_at": "2025-12-08T19:09:04.055Z"
    }
  ]
}
```

**Status**: ✅ Working (Powers customer dashboard)

---

## 🏢 Processor Dashboard (Grecert)

### 10. Get All Leads (Processor)
```
GET /api/processor/all-leads
```

**Description**: Get ALL leads from database (no user filtering) for Grecert processor dashboard

**Response**:
```json
{
  "success": true,
  "count": 7,
  "leads": [
    {
      "id": "mongodb-id",
      "email": "user1@example.com",
      "name": "User 1",
      "status": "new",
      "vehicle_data": {...},
      "cae_results": {...}
    },
    {
      "id": "mongodb-id",
      "email": "user2@example.com",
      "name": "User 2",
      "status": "processing",
      "vehicle_data": {...},
      "cae_results": {...}
    }
  ]
}
```

**Difference from `/api/leads/user/<email>`**:
- `/api/leads/user/<email>` - Filtered by user (customer view)
- `/api/processor/all-leads` - No filter, shows all users (processor view)

**Status**: ⚠️ Endpoint defined but returns errors (scope issue)

**Location in Code**: Line 904 in `backend/api_server.py`

**Current Issue**: 
```
NameError: name 'db' is not defined
NameError: name 'logger' is not defined
```

**Fix Needed**: Move endpoint definition to where Flask app context variables are available (between lines 638-897)

---

## 🔗 Strict Schema API (Port 5062)

### Additional API on Port 5062

**Base URL**: `http://localhost:5062`

### 11. Get Vehicles (Strict Schema)
```
GET /api/v2/vehicles/<email>
```

**Description**: Get vehicles in strict ADEME 2025 schema format

**Example**: `/api/v2/vehicles/travisedwarddayton@gmail.com`

**Response**: See `STRICT_SCHEMA_API.md` for complete format

**Status**: ✅ Working (Port 5062)

---

### 12. Get Single Vehicle (Strict Schema)
```
GET /api/v2/vehicle/<matricula>?email=<email>
```

**Description**: Get single vehicle in strict schema format

**Example**: `/api/v2/vehicle/7010MLK?email=travisedwarddayton@gmail.com`

**Response**: Complete vehicle data with TRA050, TRA020, TRA010 details

**Status**: ✅ Working (Port 5062)

---

## 📋 Endpoint Summary Table

| # | Endpoint | Method | Port | Status | Purpose |
|---|----------|--------|------|--------|---------|
| 1 | `/health` | GET | 5061 | ✅ Working | Health check |
| 2 | `/api/extract-pdf` | POST | 5061 | ✅ Working | Extract PDF with Gemini |
| 3 | `/api/batch-extract` | POST | 5061 | ✅ Working | Batch PDF extraction |
| 4 | `/api/auth/google/callback` | POST | 5061 | ✅ Working | Google OAuth |
| 5 | `/api/auth/session` | GET | 5061 | ✅ Working | Session validation |
| 6 | `/api/save-lead` | POST | 5061 | ✅ Working | Save vehicle lead |
| 7 | `/api/leads/all` | GET | 5061 | ✅ Working | Get all leads (admin) |
| 8 | `/api/leads/<id>/status` | PUT | 5061 | ✅ Working | Update lead status |
| 9 | `/api/leads/user/<email>` | GET | 5061 | ✅ Working | Get user leads |
| 10 | `/api/processor/all-leads` | GET | 5061 | ⚠️ Error | Processor dashboard |
| 11 | `/api/v2/vehicles/<email>` | GET | 5062 | ✅ Working | Strict schema (all) |
| 12 | `/api/v2/vehicle/<matricula>` | GET | 5062 | ✅ Working | Strict schema (single) |

---

## 🧪 Testing Commands

### Test Backend (Port 5061)
```bash
# Health check
curl http://localhost:5061/health | jq

# Get user leads (customer view)
curl http://localhost:5061/api/leads/user/travisedwarddayton@gmail.com | jq

# Processor endpoint (currently broken)
curl http://localhost:5061/api/processor/all-leads | jq
```

### Test via Proxy (Port 5060)
```bash
# Same endpoints work through proxy
curl http://localhost:5060/api/leads/user/travisedwarddayton@gmail.com | jq
curl http://localhost:5060/api/processor/all-leads | jq
```

### Test Strict Schema API (Port 5062)
```bash
# All vehicles strict schema
curl http://localhost:5062/api/v2/vehicles/travisedwarddayton@gmail.com | jq

# Single vehicle strict schema
curl "http://localhost:5062/api/v2/vehicle/7010MLK?email=travisedwarddayton@gmail.com" | jq
```

---

## 🔧 Proxy Server Configuration

**File**: `proxy_server.py` (Port 5060)

**Behavior**:
- Serves Flutter static files from `build/web/`
- Forwards all `/api/*` requests to Backend (Port 5061)
- Adds CORS headers
- Preserves authentication headers

**Proxy Flow**:
```
Flutter Web (Browser)
    ↓
Proxy Server (Port 5060)
    ↓ /api/* requests forwarded to ↓
Backend API (Port 5061)
    ↓
MongoDB / Redis
```

---

## ⚠️ Known Issues

### Processor Endpoint (`/api/processor/all-leads`)

**Issue**: Returns 500 error with `NameError: name 'db' is not defined`

**Root Cause**: Endpoint defined at line 904, but Flask app context variables (`db`, `logger`) are not in scope

**Fix**: Move endpoint definition to lines 638-897 where other endpoints are defined and have access to Flask app context

**Current Code Location**: Line 904 (WRONG)
```python
@app.route('/api/processor/all-leads', methods=['GET'])
def get_all_leads_processor():
    try:
        leads_collection = db['leads']  # ❌ db is undefined here
```

**Should be placed**: Between lines 638-897 with other endpoints

---

## 📚 Related Documentation

- **Strict Schema API**: See `STRICT_SCHEMA_API.md`
- **Processor Dashboard**: See `PROCESSOR_DASHBOARD_GRECERT.md`
- **All 3 KPIs**: See `ALL_3_KPIS_COMPLETE.md`
- **Gemini API**: See `GEMINI_API_RESTORED.md`

---

## 🎯 Summary

**Total Endpoints**: 12  
**Working**: 11 (✅)  
**Broken**: 1 (⚠️ `/api/processor/all-leads`)  

**Ports**:
- **5060**: Proxy + Flutter static files
- **5061**: Main backend API (11 endpoints)
- **5062**: Strict schema API (2 endpoints)

**Databases**:
- **MongoDB**: Stores all lead data
- **Redis**: Session management
- **Firebase**: Authentication only (no Firestore used)

---

**Last Updated**: 2025-12-10  
**Git Commit**: d91db3f  
**Branch**: tra020
