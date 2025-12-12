# 🔍 TITULAR & CIF FIELDS MISSING - ROOT CAUSE ANALYSIS

## 🎯 ISSUE DISCOVERED

**Problem**: `titular` and `cif` fields are **NOT being saved** to the database, even though they are:
1. ✅ Extracted from Gemini response
2. ✅ Mapped in `_convertGeminiResponse()` 
3. ✅ Stored in `ITVRecord` model

**Why**: The dashboard's save-lead API call **omits these fields** when sending data to backend.

---

## 🐛 ROOT CAUSE

### **Code Location**: `lib/screens/dashboard_screen.dart` (Lines 366-373)

**Current Code**:
```dart
'vehicle_data': {
  'matricula': record.matricula,
  'tipo': record.tipoVehiculo,
  'fecha_matriculacion': record.fechaMatriculacion,
  'bastidor': record.bastidor,
  'marca': record.marca,
  'modelo': record.modelo,
  // ❌ MISSING: titular
  // ❌ MISSING: cif
},
```

**What Should Be Sent**:
```dart
'vehicle_data': {
  'matricula': record.matricula,
  'tipo': record.tipoVehiculo,
  'fecha_matriculacion': record.fechaMatriculacion,
  'bastidor': record.bastidor,
  'marca': record.marca,
  'modelo': record.modelo,
  'titular': record.titular,        // ✅ ADD THIS
  'cif': record.cif,                // ✅ ADD THIS
},
```

---

## 🔍 DATA FLOW ANALYSIS

### **Step 1: Gemini Extracts Data** ✅
Backend returns:
```json
{
  "titular_actual": {
    "nombre": "AUTOS CARBALLO SLU",
    "nif_cif": "B12345678"
  }
}
```

### **Step 2: Flutter Processes Data** ✅
`_convertGeminiResponse()` correctly maps:
```dart
final titularActual = geminiData['titular_actual'] ?? {};
result['titular'] = titularActual['nombre'];      // ✅ CORRECT
result['cif'] = titularActual['nif_cif'];         // ✅ CORRECT
```

### **Step 3: ITVRecord Stores Data** ✅
`ITVRecord` model has fields:
```dart
final String? titular;   // ✅ Field exists
final String? cif;       // ✅ Field exists
```

### **Step 4: Dashboard Saves to Database** ❌ **FAILS HERE**
Dashboard omits titular and cif:
```dart
'vehicle_data': {
  'matricula': record.matricula,    // ✅ Sent
  'bastidor': record.bastidor,      // ✅ Sent
  'marca': record.marca,            // ✅ Sent
  'modelo': record.modelo,          // ✅ Sent
  // ❌ 'titular': record.titular,  // NOT SENT
  // ❌ 'cif': record.cif,          // NOT SENT
},
```

---

## 📊 IMPACT ANALYSIS

### **Current Database State**:

**1022LKX Record**:
```json
{
  "vehicle_data": {
    "matricula": "1022LKX",
    "bastidor": "WDB9076571P152587",
    "marca": "MERCEDES",
    "modelo": "SPRINTER",
    "tipo": "AUTOBUS",
    "fecha_matriculacion": "2020-11-10",
    "titular": null,           // ❌ NULL (should be "AUTOS CARBALLO SLU")
    "cif": null                // ❌ NULL (should be "B12345678" if available)
  },
  "extracted_data": {
    "titular_actual": {
      "nombre": "AUTOS CARBALLO SLU",    // ✅ Data exists here
      "nif_cif": null
    }
  }
}
```

---

## ✅ SOLUTION

### **Fix: Update Dashboard Save-Lead Code**

**File**: `lib/screens/dashboard_screen.dart`  
**Lines**: 366-373

**Change From**:
```dart
'vehicle_data': {
  'matricula': record.matricula,
  'tipo': record.tipoVehiculo,
  'fecha_matriculacion': record.fechaMatriculacion,
  'bastidor': record.bastidor,
  'marca': record.marca,
  'modelo': record.modelo,
},
```

**Change To**:
```dart
'vehicle_data': {
  'matricula': record.matricula,
  'tipo': record.tipoVehiculo,
  'fecha_matriculacion': record.fechaMatriculacion,
  'bastidor': record.bastidor,
  'marca': record.marca,
  'modelo': record.modelo,
  'titular': record.titular,      // ✅ ADD THIS
  'cif': record.cif,              // ✅ ADD THIS
},
```

---

## 🎯 EXPECTED RESULTS AFTER FIX

### **Before Fix**:
```json
{
  "vehicle_data": {
    "titular": null,  // ❌ Always null
    "cif": null       // ❌ Always null
  }
}
```

### **After Fix**:
```json
{
  "vehicle_data": {
    "titular": "AUTOS CARBALLO SLU",  // ✅ Populated
    "cif": "B12345678"                // ✅ Populated (if available)
  }
}
```

---

## 📋 VERIFICATION STEPS

After applying the fix:

1. **Rebuild Flutter app**: `flutter build web --release`
2. **Restart services**: Clear cache and restart
3. **Upload test PDF**: Upload a PDF with known titular data
4. **Check database**: Verify `vehicle_data.titular` and `vehicle_data.cif` are populated
5. **Check UI**: Verify dashboard displays titular information

---

## 💡 WHY THIS HAPPENED

The dashboard save-lead code was written to only save **essential vehicle identification fields** (matricula, bastidor, marca, modelo, tipo). The owner/titular information was considered **secondary** or was expected to be extracted from `extracted_data` when needed.

However, this creates inconsistency:
- ✅ Vehicle fields: marca, modelo, tipo ARE in `vehicle_data`
- ❌ Owner fields: titular, cif are NOT in `vehicle_data`
- ⚠️ Result: UI code needs to check two places for data

**Better Approach**: Save ALL extracted fields to `vehicle_data` for consistency.

---

## 🎯 RECOMMENDATION

**Priority**: HIGH  
**Effort**: LOW (2-line code change)  
**Impact**: HIGH (fixes missing titular/cif for all future uploads)

**Action Required**:
1. Add `'titular': record.titular,` to vehicle_data
2. Add `'cif': record.cif,` to vehicle_data
3. Rebuild and deploy
4. Test with PDF upload
5. Verify database has titular and cif populated

---

## 📊 SUMMARY

**Root Cause**: Dashboard save-lead code omits titular and cif fields  
**Location**: `lib/screens/dashboard_screen.dart` lines 366-373  
**Fix**: Add 2 lines to include titular and cif in vehicle_data  
**Impact**: All future uploads will have titular and cif populated  
**Existing Records**: Will need re-upload to populate these fields

