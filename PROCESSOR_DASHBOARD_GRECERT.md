# Grecert Processor Dashboard

**Status**: ⚠️ **IN PROGRESS** - Frontend complete, backend endpoint needs fixing

---

## Overview

A separate processor-facing dashboard for Grecert to view all vehicle leads in a table format with CSV download capability. Uses a different URL (`/processor`) to keep workflows separate from customer-facing pages.

---

## ✅ Completed Features

### Frontend (Flutter)

**File**: `lib/screens/processor_dashboard_screen.dart`

**Features**:
- ✅ Data table with Grecert-specified columns
- ✅ Search functionality (matricula, tipo, email)
- ✅ CSV download button
- ✅ Real-time lead count display
- ✅ Responsive table layout
- ✅ Status badges (new, processing, completed, rejected)
- ✅ Refresh button

**URL**: `https://your-domain.com/#/processor`

### Table Columns (Matching Grecert Format)

| Column | Description | Data Source |
|--------|-------------|-------------|
| Matricu | Vehicle registration | `vehicle_data.matricula` |
| Fecha penúlti | Penultimate ITV date | Not available yet |
| Lectura ki ´ | Odometer reading (penultimate) | `TRA050.standard_km_year` |
| Fecha últi | Last ITV date | `vehicle_data.fecha_matriculacion` |
| Lectura ki | Odometer reading (last) | `TRA050.standard_km_year` |
| Días entr | Days between ITVs | Not available yet |
| km ITVs | Km between ITVs | Not available yet |
| km 1 año | Km in last year | `TRA050.standard_km_year` |
| km int | International km | 0 (default) |
| km nac | National km | `TRA050.standard_km_year` |
| Comentarios | Comments | Empty |
| Email | User email | `lead.email` |
| Estado | Status | `lead.status` |

---

## ⚠️ TODO: Backend Endpoint

**Endpoint**: `GET /api/processor/all-leads`

**Issue**: Endpoint placement in Flask app causes scope errors (db and logger undefined)

**Current Status**: Endpoint added to `backend/api_server.py` but needs to be moved to correct location where Flask app context variables are accessible.

**Required Response Format**:
```json
{
  "success": true,
  "count": 7,
  "leads": [
    {
      "email": "user@example.com",
      "status": "new",
      "vehicle_data": {
        "matricula": "7010MLK",
        "tipo": "CAMION FRIGORRED",
        "fecha_matriculacion": "2023-08-18 00:00:00.000"
      },
      "cae_results": {
        "TRA050": {
          "standard_km_year": 53508,
          ...
        }
      }
    }
  ]
}
```

**Fix Needed**:
1. Find correct location in `api_server.py` where `db` and `logger` are in scope
2. Move endpoint definition to that location (likely around lines 638-897)
3. Restart backend
4. Test: `curl http://localhost:5061/api/processor/all-leads`

---

## 🎯 How It Works

### Customer vs Processor Separation

**Customer Pages** (`/` , `/home`):
- Firebase authentication required
- Shows only user's own vehicles
- Upload and manage own documents
- View own CAE calculations

**Processor Page** (`/processor`):
- Separate URL for Grecert internal use
- No authentication (internal tool)
- Shows ALL vehicles from ALL users
- Export capability for processing
- Different UI optimized for data review

### Data Flow

```
MongoDB (leads collection)
    ↓
Backend API: /api/processor/all-leads
    ↓
Proxy Server (Port 5060)
    ↓
Flutter Web (/processor route)
    ↓
Processor Dashboard Table
    ↓
CSV Download
```

---

## 📋 Implementation Details

### Routing Setup

**File**: `lib/main.dart`

```dart
routes: {
  '/home': (context) => const HomeScreen(),
  '/processor': (context) => const ProcessorDashboardScreen(),
},
onUnknownRoute: (settings) {
  if (settings.name == '/processor' || settings.name == '/#/processor') {
    return MaterialPageRoute(
      builder: (context) => const ProcessorDashboardScreen(),
    );
  }
  return MaterialPageRoute(
    builder: (context) => const AuthCheckScreen(),
  );
},
```

### CSV Download

When user clicks "Download CSV" button:
1. Converts all lead data to CSV format
2. Creates blob in browser
3. Triggers download with timestamp filename
4. Format: `grecert_leads_[timestamp].csv`

**CSV Headers**:
```
Matricu,Fecha penúlti,Lectura ki ´,Fecha últi,Lectura ki,Días entr,km ITVs,km 1 año,km int,km nac,Comentarios
```

---

## 🧪 Testing (Once Backend is Fixed)

### 1. Access Processor Dashboard
```
https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai/#/processor
```

### 2. Verify Features
- [ ] Table loads with all vehicles
- [ ] Search works (type matricula)
- [ ] Download CSV button works
- [ ] Refresh button reloads data
- [ ] Status badges display correctly
- [ ] All columns show data

### 3. Test Backend Endpoint
```bash
curl http://localhost:5061/api/processor/all-leads | jq
```

Expected output:
```json
{
  "success": true,
  "count": 7,
  "leads": [...]
}
```

---

## 🔧 Next Steps

1. **Fix Backend Endpoint**:
   - Move `/api/processor/all-leads` to correct location in `api_server.py`
   - Ensure `db` and `logger` are in scope
   - Test endpoint returns 200 with data

2. **Add ITV Data Fields**:
   - Extract from DGT reports
   - Populate `penultima_itv_km`, `ultima_itv_km`
   - Calculate `dias_entre_itv`

3. **Enhanced Filtering**:
   - Add date range filter
   - Add status filter dropdown
   - Add vehicle type filter

4. **Export Options**:
   - Add Excel export
   - Add PDF report generation
   - Add email report feature

5. **Authentication** (Optional):
   - Add basic auth for processor page
   - Separate login for Grecert users
   - Role-based access control

---

## 📊 Data Mapping

| Grecert Column | MongoDB Path | Status |
|----------------|--------------|--------|
| Matricu | `vehicle_data.matricula` | ✅ Available |
| Fecha penúlti | N/A | ❌ Need ITV data |
| Lectura ki ´ | `TRA050.standard_km_year` | ✅ Available |
| Fecha últi | `vehicle_data.fecha_matriculacion` | ✅ Available |
| Lectura ki | `TRA050.standard_km_year` | ✅ Available |
| Días entr | N/A | ❌ Need ITV data |
| km ITVs | N/A | ❌ Need ITV data |
| km 1 año | `TRA050.standard_km_year` | ✅ Available |
| km int | Hardcoded 0 | ✅ Available |
| km nac | `TRA050.standard_km_year` | ✅ Available |
| Comentarios | Empty | ✅ Available |

---

## 🎨 UI Screenshot (Text Description)

```
┌─────────────────────────────────────────────────────────────────┐
│ 🏢 Grecert - Processor Dashboard          🔄 Refresh  📥 CSV   │
├─────────────────────────────────────────────────────────────────┤
│ 🔍 Search by matricula, tipo, or email...                      │
├─────────────────────────────────────────────────────────────────┤
│ Total Leads: 7    Filtered: 7                                  │
├─────────────────────────────────────────────────────────────────┤
│ Matricu│Fecha penúlti│Lectura ki│...│Email         │Estado    │
│ 7010MLK│      -      │ 53.508   │...│user@email.com│  NEW     │
│ 5442MFB│      -      │ 15.815   │...│user@email.com│  NEW     │
│  ...   │     ...     │   ...    │...│     ...      │   ...    │
└─────────────────────────────────────────────────────────────────┘
```

---

## ✅ Summary

**What's Done**:
- ✅ Flutter processor dashboard screen
- ✅ Routing for `/processor` URL
- ✅ Data table UI with all columns
- ✅ CSV download functionality
- ✅ Search and filter
- ✅ Status display

**What's Needed**:
- ❌ Fix backend endpoint scope issue
- ❌ Add missing ITV data fields
- ❌ Test end-to-end functionality

**Git Commit**: `14657db`  
**Branch**: `tra020`  
**Status**: Frontend complete, backend needs debugging

---

**Next Action**: Fix `get_all_leads_processor()` function placement in `backend/api_server.py` to resolve scope errors.
