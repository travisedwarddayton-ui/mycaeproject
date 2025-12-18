# 🚛 Grecert TRA020 Processor - Complete Workflow

## 📋 Overview

**Purpose**: Web application for Grecert administrators to upload PDF DGT vehicle reports, extract data using Gemini AI, process through TRA020 business rules, store in MongoDB, and display results.

**Live URLs**:
- **Frontend UI**: https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html
- **Backend API**: https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai
- **Health Check**: https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/health

---

## 🔄 Complete Workflow

### 1️⃣ **User Uploads PDF**
```
User Action: 
- Opens Grecert UI
- Enters client NIF/CIF list (e.g., "B12345678, TRANSPORTES SA")
- Drags/drops PDF DGT reports or clicks to select
- Clicks "🚀 Process All Files"
```

### 2️⃣ **Frontend Processing Loop** (for each PDF)

#### **Step A: Extract PDF with Gemini API**
```javascript
POST https://5061-.../api/extract-pdf
Content-Type: multipart/form-data

Body:
- pdf: [PDF file binary]

Response:
{
  "success": true,
  "vehicle_data": {
    "matricula": "1234ABC",
    "bastidor": "VF123...",
    "titular": {
      "nombre": "TRANSPORTES SA",
      "nif": "B12345678"
    },
    "historial_inspecciones": [
      {
        "fecha": "15/03/2024",
        "resultado": "FAVORABLE",
        "kilometros": 125000
      },
      ...
    ],
    ...
  }
}
```

**Backend**: `backend/services/gemini_extractor.py`
- Converts PDF to base64
- Sends to Gemini 2.5 Pro API
- Extracts 200+ DGT fields
- Returns structured JSON

#### **Step B: Process with TRA020 Business Rules**
```javascript
POST https://5061-.../api/tra020/process
Content-Type: application/json

Body:
{
  "vehicle_data": { ... extracted data ... },
  "client_list": ["B12345678", "TRANSPORTES SA"],
  "km_int": 0
}

Response:
{
  "success": true,
  "result": {
    "Matrícula": "1234ABC",
    "Fecha penúlti": "15/03/2024",
    "Lectura k": 125000,
    "Fecha últ": "20/09/2024",
    "Lectura k_2": 145000,
    "Días entre": 189,
    "km ITVs": 20000,
    "km 1 año": 24662.16,
    "km int": 0,
    "km nac": 24662.16,
    "Comentarios": ""
  }
}
```

**Backend**: `backend/services/tra020_processor.py`
- Validates client ownership (BR-001)
- Validates renting status (BR-002, BR-003)
- Filters invalid inspections (BR-005, BR-006)
- Calculates distances (BR-007, BR-008, BR-009)
- Generates Spanish comments
- Returns 11-column TRA020 format

#### **Step C: Save to MongoDB**
```javascript
POST https://5061-.../api/save-lead
Content-Type: application/json

Body:
{
  "email": "grecert@processor.com",
  "name": "Grecert Processor",
  "auth_method": "processor",
  "vehicle_data": { ... },
  "caeCalculation": {
    "tra020_result": { ... }
  }
}

Response:
{
  "success": true,
  "lead_id": "67abc123...",
  "metadata": { ... }
}
```

**Backend**: `backend/services/database.py`
- Connects to MongoDB (Firestore API)
- Saves to `cae-express-tra020.leads` collection
- Returns document ID

### 3️⃣ **Display Results**

Frontend renders results in TRA020 format table:

| Matrícula | Fecha penúlti | Lectura k | Fecha últ | Lectura k | Días entre | km ITVs | km 1 año | km int | km nac | Comentarios |
|-----------|---------------|-----------|-----------|-----------|------------|---------|----------|--------|--------|-------------|
| 1234ABC   | 15/03/2024    | 125.000   | 20/09/2024| 145.000   | 189        | 20.000  | 24.662,16| 0      | 24.662,16 | - |
| 5678DEF   | 10/02/2024    | 95.000    | 15/08/2024| 105.000   | 186        | 10.000  | 19.729,73| 0      | 19.729,73 | - |

**Features**:
- ✅ Spanish number formatting (1.234,56)
- ✅ Color coding (green = eligible, red = not eligible)
- ✅ Statistics (Total / Eligible / Not Eligible)
- ✅ Full comment visibility on hover

---

## 🎯 TRA020 Business Rules Implemented

### **Client Validation**
- **BR-001**: Client ownership validation
  - Checks if vehicle owner matches client NIF/CIF list
  - Tracks ownership history with date ranges
  
- **BR-002**: Renting status validation
  - Validates 14-month rental period requirement
  - Checks rental start/end dates

- **BR-003**: Date cutoff (01/01/2023)
  - Tracks ownership changes after this date
  - Generates specific comments for transitions

### **BAJAS (Decommissioning)**
- **BR-004**: Detect vehicles decommissioned after 01/01/2023
  - Comment: "Vehículo de baja del [start] hasta el [end]"

### **Inspection Filtering**
- **BR-005**: Filter invalid ITV results
  - Skip inspections with "DESFAVORABLE" or "NEGATIVO" result
  
- **BR-006**: Filter decreasing odometer readings
  - Skip inspection if kilometros < previous reading
  - Detects odometer rollback or errors

### **Distance Calculations**
- **BR-007**: Calculate km ITVs
  - Formula: `km ITVs = Lectura k_2 - Lectura k`
  - Uses last 2 valid inspections

- **BR-008**: Calculate km 1 año (annual distance)
  - Formula: `km 1 año = (km ITVs / Días entre) × 365.25`
  - Extrapolates to yearly distance

- **BR-009**: Calculate km nac (national km)
  - Formula: `km nac = km 1 año - km int`
  - Subtracts international km from tachograph

---

## 🗄️ Database Schema

**Collection**: `cae-express-tra020.leads`

```json
{
  "_id": "67abc123...",
  "email": "grecert@processor.com",
  "name": "Grecert Processor",
  "auth_method": "processor",
  "status": "new",
  "created_at": "2024-03-20T10:30:00Z",
  "updated_at": "2024-03-20T10:30:00Z",
  "vehicle_data": {
    "matricula": "1234ABC",
    "bastidor": "VF123...",
    "titular": { ... },
    "historial_inspecciones": [ ... ],
    ...
  },
  "caeCalculation": {
    "tra020_result": {
      "Matrícula": "1234ABC",
      "Fecha penúlti": "15/03/2024",
      "Lectura k": 125000,
      "Fecha últ": "20/09/2024",
      "Lectura k_2": 145000,
      "Días entre": 189,
      "km ITVs": 20000,
      "km 1 año": 24662.16,
      "km int": 0,
      "km nac": 24662.16,
      "Comentarios": ""
    }
  }
}
```

**Connection String**:
```
REDACTED_DB_URI
```

---

## 🔌 API Endpoints Reference

### **1. Health Check**
```bash
GET /health

Response:
{
  "status": "healthy",
  "version": "1.0.0-phase1",
  "services": {
    "mongodb": "connected",
    "gemini": "configured"
  }
}
```

### **2. Extract PDF**
```bash
POST /api/extract-pdf
Content-Type: multipart/form-data

Body:
- pdf: [PDF file]

Response:
{
  "success": true,
  "vehicle_data": { ... }
}
```

### **3. Process TRA020**
```bash
POST /api/tra020/process
Content-Type: application/json

Body:
{
  "vehicle_data": { ... },
  "client_list": ["NIF1", "NIF2"],
  "km_int": 0
}

Response:
{
  "success": true,
  "result": { ... 11-column format ... }
}
```

### **4. Save Lead**
```bash
POST /api/save-lead
Content-Type: application/json

Body:
{
  "email": "user@example.com",
  "vehicle_data": { ... },
  "caeCalculation": { ... }
}

Response:
{
  "success": true,
  "lead_id": "67abc123..."
}
```

### **5. Get All Leads (Grecert Admin)**
```bash
GET /api/processor/all-leads

Response:
{
  "success": true,
  "leads": [ ... all leads ... ],
  "metadata": {
    "total_count": 42,
    "fetch_time": 0.234
  }
}
```

### **6. Batch Process**
```bash
POST /api/tra020/batch
Content-Type: application/json

Body:
{
  "vehicles": [
    { "vehicle_data": {...}, "km_int": 0 },
    { "vehicle_data": {...}, "km_int": 0 }
  ],
  "client_list": ["NIF1", "NIF2"]
}

Response:
{
  "success": true,
  "results": [ ... ],
  "summary": {
    "total": 10,
    "eligible": 7,
    "not_eligible": 3
  }
}
```

---

## 🧪 Testing Guide

### **Manual Testing**

1. **Open Grecert UI**
   ```
   https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html
   ```

2. **Enter Client List**
   ```
   B12345678, TRANSPORTES SA, CLIENTE SL
   ```

3. **Upload Sample PDF**
   - Use DGT vehicle report PDF
   - Must contain: matricula, titular, historial_inspecciones

4. **Click "🚀 Process All Files"**
   - Watch progress bar
   - See file status change: Pending → Processing → Success

5. **Verify Results**
   - Check TRA020 table appears
   - Verify calculations
   - Check Spanish formatting
   - Hover over comments for full text

### **API Testing**

```bash
# 1. Health check
curl https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/health

# 2. Extract PDF
curl -X POST https://5061-.../api/extract-pdf \
  -F "pdf=@sample_dgt_report.pdf"

# 3. Process TRA020
curl -X POST https://5061-.../api/tra020/process \
  -H "Content-Type: application/json" \
  -d '{
    "vehicle_data": { ... },
    "client_list": ["B12345678"]
  }'

# 4. Get all leads
curl https://5061-.../api/processor/all-leads
```

### **Database Verification**

```python
from pymongo import MongoClient

client = MongoClient("mongodb://fireuser:...")
db = client["cae-express-tra020"]
leads = db["leads"]

# Count total leads
print(f"Total leads: {leads.count_documents({})}")

# Find recent leads
for lead in leads.find().sort("created_at", -1).limit(5):
    print(f"Lead {lead['_id']}: {lead['vehicle_data']['matricula']}")
```

---

## 🚀 Deployment Status

| Component | Status | URL |
|-----------|--------|-----|
| **Frontend UI** | ✅ Live | https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html |
| **Backend API** | ✅ Live | https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai |
| **MongoDB** | ✅ Connected | Firestore API |
| **Gemini API** | ✅ Configured | gemini-2.5-pro |
| **TRA020 Processor** | ✅ Operational | 9/9 Rules |

---

## 📊 System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                       GRECERT FRONTEND UI                       │
│                         (Port 8080)                             │
│  - PDF upload (drag/drop)                                       │
│  - Client list configuration                                    │
│  - Progress tracking                                            │
│  - Results table display                                        │
└─────────────────────┬───────────────────────────────────────────┘
                      │
                      │ HTTPS API Calls
                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                    BACKEND API (Flask)                          │
│                         (Port 5061)                             │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐  │
│  │  API Endpoints:                                         │  │
│  │  - POST /api/extract-pdf                                │  │
│  │  - POST /api/tra020/process                             │  │
│  │  - POST /api/save-lead                                  │  │
│  │  - GET  /api/processor/all-leads                        │  │
│  └─────────────────────────────────────────────────────────┘  │
│                                                                 │
│  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────┐ │
│  │ Gemini Extractor │  │ TRA020 Processor │  │   Database   │ │
│  │                  │  │                  │  │   Service    │ │
│  │ - PDF → base64   │  │ - BR-001 to      │  │              │ │
│  │ - Gemini 2.5 Pro │  │   BR-009         │  │ - PyMongo    │ │
│  │ - JSON response  │  │ - Distance calc  │  │ - Firestore  │ │
│  │                  │  │ - Spanish output │  │   API        │ │
│  └──────────────────┘  └──────────────────┘  └──────────────┘ │
└─────────────────────┬───────────────┬───────────────┬───────────┘
                      │               │               │
                      ▼               ▼               ▼
              ┌──────────────┐ ┌──────────┐ ┌──────────────────┐
              │  Gemini API  │ │ TRA020   │ │     MongoDB      │
              │              │ │ Business │ │   (Firestore)    │
              │ gemini-2.5   │ │  Rules   │ │                  │
              │    -pro      │ │  Engine  │ │ cae-express-     │
              │              │ │          │ │   tra020.leads   │
              └──────────────┘ └──────────┘ └──────────────────┘
```

---

## 🎓 Key Technical Decisions

### **1. Firestore MongoDB API**
- ✅ **Used**: MongoDB-compatible API from Google Firestore
- ⚠️ **Critical**: `retryWrites=false` REQUIRED (Firestore doesn't support retryable writes)
- 📝 Connection string must use `SCRAM-SHA-256` auth

### **2. Gemini 2.5 Pro**
- ✅ **Best for**: Spanish PDF extraction
- 📄 **Input**: Base64-encoded PDF
- 📊 **Output**: Structured JSON (200+ fields)
- 💰 **Cost**: ~$0.01 per page

### **3. TRA020 Business Rules**
- ✅ **Python implementation**: Pure Python logic
- 📐 **Formulas**: Spanish format (365.25 days/year)
- 💬 **Comments**: Spanish language messages
- 🔍 **Validation**: 9 business rules (BR-001 to BR-009)

### **4. Frontend Architecture**
- ✅ **Vanilla JS**: No framework needed
- 🎨 **Responsive**: Works on desktop/tablet
- ⚡ **Real-time**: Shows processing progress
- 📊 **Table**: Spanish number formatting (1.234,56)

---

## 📝 Next Steps / Future Enhancements

### **Phase 3: Integration (Week 3)**
- [ ] Connect Flutter frontend to TRA020 backend
- [ ] Migrate from client-side to backend processing
- [ ] Update Flutter UI to match Grecert design

### **Phase 4: TRA010 (Week 4)**
- [ ] Implement economic capacity calculations
- [ ] Add vehicle eligibility validation
- [ ] Create TRA010 output format

### **Phase 5: TRA050 (Week 5)**
- [ ] Research TRA050 requirements
- [ ] Implement TRA050 business rules
- [ ] Create TRA050 processor

### **Production Readiness**
- [ ] Add authentication (API keys / JWT)
- [ ] Implement rate limiting
- [ ] Add request logging
- [ ] Set up monitoring/alerting
- [ ] Create admin dashboard
- [ ] Add PDF export functionality
- [ ] Implement batch download
- [ ] Add email notifications

---

## 🤝 Support

**Documentation**:
- `GAP_ANALYSIS.md` - System gap analysis
- `TRA020_COMPLETE.md` - TRA020 implementation details
- `MONGODB_SETUP.md` - Database configuration
- `DEPLOYMENT.md` - Deployment guide

**Backend Code**:
- `backend/app.py` - Flask API server
- `backend/services/gemini_extractor.py` - Gemini integration
- `backend/services/tra020_processor.py` - TRA020 logic
- `backend/services/database.py` - MongoDB connection

**Frontend Code**:
- `grecert_processor.html` - Main UI
- `test_tra020.html` - Testing interface

**Contact**: For technical support, check GitHub repository or backend logs.

---

## ✅ Verification Checklist

- [x] Backend health endpoint responds
- [x] Gemini API key configured
- [x] MongoDB connection established
- [x] TRA020 processor initialized with 3 clients
- [x] Frontend UI accessible
- [x] PDF upload works
- [x] Gemini extraction returns data
- [x] TRA020 processing calculates correctly
- [x] MongoDB saves leads
- [x] Results display in table
- [x] Spanish formatting applied
- [x] Statistics update correctly
- [x] All 9 business rules implemented
- [x] Distance calculations accurate
- [x] Comments generated in Spanish

**Status**: 🟢 **FULLY OPERATIONAL** - Ready for Production Testing

---

**Last Updated**: 2024-12-18  
**Version**: 1.0.0-phase2  
**TRA020**: 100% Complete (9/9 Rules)
