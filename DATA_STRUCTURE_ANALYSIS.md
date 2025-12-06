# Data Structure Analysis - Flutter App vs MongoDB Backend API

## 📊 Complete Data Flow Analysis

### 1. Flutter App Sends (auth_screen.dart)

```dart
final leadData = {
  // ✅ Core fields
  'name': _nameController.text,
  'email': _emailController.text,
  'phone': _phoneController.text,
  'company': _companyController.text.isEmpty ? null : _companyController.text,
  
  // ✅ Metadata
  'auth_method': 'email',
  'created_at': DateTime.now().toIso8601String(),
  'gdpr_consent': true,
  'gdpr_consent_date': DateTime.now().toIso8601String(),
  
  // ✅ Complex objects
  'vehicle_data': widget.vehicleData ?? {},
  'cae_results': widget.caeResults ?? {},
};
```

### 2. FirebaseService Transforms (firebase_service.dart)

```dart
// _saveViaMongoBackend() prepares payload:
final payload = {
  'name': leadData['name'],                                    // ✅ Pass-through
  'email': leadData['email'],                                  // ✅ Pass-through
  'phone': leadData['phone'],                                  // ✅ Pass-through
  'company': leadData['company'] ?? '',                        // ✅ Null → empty string
  'vehicle_data': leadData['vehicle_data'] ?? {},              // ✅ Pass-through
  'cae_results': leadData['cae_results'] ?? {},                // ✅ Pass-through
  'gdpr_consent': leadData['gdpr_consent'] ?? true,            // ✅ Pass-through
  'created_at': leadData['created_at'] ?? DateTime.now().toIso8601String(), // ✅ Pass-through
  'status': 'new',                                             // ✅ Added by service
  'source': 'web_app_fallback',                                // ✅ Added by service
};
```

### 3. MongoDB Backend API Receives (mongodb_backend_api.py)

```python
# Required fields validation (lines 49-52)
required_fields = ['name', 'email', 'gdpr_consent']
for field in required_fields:
    if field not in lead_data:
        return jsonify({'error': f'Missing required field: {field}'}), 400

# GDPR validation (lines 55-56)
if not lead_data.get('gdpr_consent'):
    return jsonify({'error': 'GDPR consent required'}), 400

# Document preparation (lines 59-61)
lead_data['server_timestamp'] = datetime.now().isoformat()    # ✅ Added by backend
lead_data['status'] = lead_data.get('status', 'new')          # ✅ Defaults to 'new'
lead_data['source'] = lead_data.get('source', 'web_app_mongodb') # ✅ Defaults if missing

# Insert (line 64)
result = leads_collection.insert_one(lead_data)               # ✅ Saves ALL fields
```

---

## ✅ Field-by-Field Compatibility Analysis

| Field | Flutter Sends | Service Transforms | Backend Expects | Status |
|-------|---------------|-------------------|-----------------|--------|
| **name** | ✅ String | ✅ Pass-through | ✅ Required | **MATCH** |
| **email** | ✅ String | ✅ Pass-through | ✅ Required | **MATCH** |
| **phone** | ✅ String | ✅ Pass-through | ✅ Optional | **MATCH** |
| **company** | ✅ String/null | ✅ null → '' | ✅ Optional | **MATCH** |
| **gdpr_consent** | ✅ true (bool) | ✅ Pass-through | ✅ Required | **MATCH** |
| **created_at** | ✅ ISO timestamp | ✅ Pass-through | ✅ Optional | **MATCH** |
| **vehicle_data** | ✅ Map/empty | ✅ Pass-through | ✅ Optional | **MATCH** |
| **cae_results** | ✅ Map/empty | ✅ Pass-through | ✅ Optional | **MATCH** |
| **status** | ❌ Not sent | ✅ Added: 'new' | ✅ Optional | **COMPATIBLE** |
| **source** | ❌ Not sent | ✅ Added: 'web_app_fallback' | ✅ Optional | **COMPATIBLE** |
| **auth_method** | ✅ 'email' | ❌ **NOT PASSED** | ❌ **NOT EXPECTED** | **DROPPED** |
| **gdpr_consent_date** | ✅ ISO timestamp | ❌ **NOT PASSED** | ❌ **NOT EXPECTED** | **DROPPED** |
| **server_timestamp** | ❌ Not sent | ❌ Not added | ✅ Added by backend | **BACKEND ADDS** |

---

## 🚨 Data Loss Issues Identified

### ⚠️ **Issue 1: `auth_method` field is LOST**

**Flutter sends:**
```dart
'auth_method': 'email'
```

**Service drops it:**
```dart
// _saveViaMongoBackend() does NOT include auth_method
final payload = {
  'name': leadData['name'],
  // ... auth_method NOT HERE
};
```

**Backend never receives it:**
```python
# Document will NOT contain auth_method field
```

**Impact**: You cannot distinguish between:
- Email/password registrations (`'auth_method': 'email'`)
- Google sign-in registrations (`'auth_method': 'google'`)

### ⚠️ **Issue 2: `gdpr_consent_date` field is LOST**

**Flutter sends:**
```dart
'gdpr_consent_date': DateTime.now().toIso8601String()
```

**Service drops it:**
```dart
// _saveViaMongoBackend() does NOT include gdpr_consent_date
```

**Backend never receives it:**
```python
# Document will NOT contain gdpr_consent_date field
```

**Impact**: 
- No audit trail of WHEN user accepted GDPR terms
- Potential GDPR compliance issue (should record acceptance timestamp)

---

## 🔧 Recommended Fixes

### Fix 1: Pass ALL fields from Flutter to backend

**Update `firebase_service.dart` line 70-81:**

```dart
// ❌ CURRENT (drops fields)
final payload = {
  'name': leadData['name'],
  'email': leadData['email'],
  'phone': leadData['phone'],
  'company': leadData['company'] ?? '',
  'vehicle_data': leadData['vehicle_data'] ?? {},
  'cae_results': leadData['cae_results'] ?? {},
  'gdpr_consent': leadData['gdpr_consent'] ?? true,
  'created_at': leadData['created_at'] ?? DateTime.now().toIso8601String(),
  'status': 'new',
  'source': 'web_app_fallback',
};

// ✅ RECOMMENDED (pass all fields)
final payload = Map<String, dynamic>.from(leadData);
payload['status'] = 'new';
payload['source'] = 'web_app_fallback';
```

### Fix 2: Backend accepts all fields

**MongoDB backend already accepts ALL fields:**
```python
# Line 64: Saves EVERYTHING in lead_data
result = leads_collection.insert_one(lead_data)
```

**No backend changes needed** - it already saves any fields sent to it.

---

## 📊 Current Behavior vs Fixed Behavior

### Current Behavior (WITH DATA LOSS)

```javascript
// Document saved to /leads collection
{
  "_id": "693415c2...",
  "name": "Juan García",
  "email": "juan@example.com",
  "phone": "+34 600 123 456",
  "company": "Test Company",
  "vehicle_data": { ... },
  "cae_results": { ... },
  "gdpr_consent": true,
  "created_at": "2025-12-06T12:00:00.000Z",
  "status": "new",
  "source": "web_app_fallback",
  "server_timestamp": "2025-12-06T12:00:01.123456",
  
  // ❌ MISSING FIELDS:
  // "auth_method": "email"  ← LOST
  // "gdpr_consent_date": "2025-12-06T12:00:00.000Z"  ← LOST
}
```

### Fixed Behavior (ALL DATA PRESERVED)

```javascript
// Document saved to /leads collection
{
  "_id": "693415c2...",
  "name": "Juan García",
  "email": "juan@example.com",
  "phone": "+34 600 123 456",
  "company": "Test Company",
  "vehicle_data": { ... },
  "cae_results": { ... },
  "gdpr_consent": true,
  "created_at": "2025-12-06T12:00:00.000Z",
  "status": "new",
  "source": "web_app_fallback",
  "server_timestamp": "2025-12-06T12:00:01.123456",
  
  // ✅ NOW INCLUDED:
  "auth_method": "email",
  "gdpr_consent_date": "2025-12-06T12:00:00.000Z"
}
```

---

## 🎯 Summary

### Data Flow Status

✅ **Core fields**: name, email, phone, company → **WORKING**
✅ **GDPR consent flag**: gdpr_consent → **WORKING**
✅ **Complex objects**: vehicle_data, cae_results → **WORKING**
✅ **Timestamps**: created_at, server_timestamp → **WORKING**
✅ **Metadata**: status, source → **WORKING**

❌ **Auth tracking**: auth_method → **LOST IN TRANSIT**
❌ **GDPR audit**: gdpr_consent_date → **LOST IN TRANSIT**

### Severity

- **HIGH**: `auth_method` loss prevents distinguishing email vs Google registrations
- **MEDIUM**: `gdpr_consent_date` loss may cause GDPR compliance issues

### Action Required

**Immediate fix**: Update `_saveViaMongoBackend()` to pass ALL fields using `Map.from(leadData)`
