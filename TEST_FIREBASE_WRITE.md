# Testing Firebase Write from Flutter Web App

## Current Status

### ✅ What's Working:
1. **Proxy Server**: Running on port 5060 ✅
2. **Backend API**: Healthy on port 5061 ✅
3. **MongoDB Backend**: Connected to Firestore via MongoDB protocol ✅
4. **PDF Upload**: Fixed (no more 501 errors) ✅
5. **`leads` Collection**: Exists with 1 test document ✅

### ❓ What Needs Testing:
- **Firebase Web SDK writes** from Flutter app
- **Firestore security rules** allowing `gdpr_consent == true`

## Why You See `dgt-data` Instead of `leads`

The `dgt-data` collection in your Firebase Console screenshot is **NOT** from the Flutter app. It's probably:
- An old test collection
- From a different part of the system
- Created manually for testing

The Flutter app is configured to write to the `leads` collection, which **DOES exist** but may not be visible in the UI yet if it was created via MongoDB protocol.

## Current Security Rules

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Allow anyone to create leads (user registration)
    match /leads/{leadId} {
      allow create: if request.resource.data.gdpr_consent == true;
      allow read, update, delete: if false;
    }
  }
}
```

### What This Means:
- ✅ **Create**: Allowed if `gdpr_consent` field is `true`
- ❌ **Read/Update/Delete**: Blocked for everyone

## Testing Plan

### Step 1: Verify Current Setup
```bash
# Check all servers are running
ps aux | grep -E "(proxy|api_server|mongodb)" | grep -v grep

# Test endpoints
curl http://localhost:5060/api/health  # Should return backend health
curl http://localhost:5062/api/leads/count  # Should return {"count": 1}
```

### Step 2: Test Flutter App Registration

1. **Open App**: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
2. **Open DevTools**: Press F12, go to Console tab
3. **Upload PDF**: Select a vehicle PDF file
4. **View Results**: Should show CAE calculations
5. **Register**: Click "Reclamar Mi Dinero", accept GDPR, fill form
6. **Submit**: Click "Crear Cuenta"

### Step 3: Check Console Output

**Expected Output (Success)**:
```
🔥 Firebase: Attempting to save lead...
🔥 Firebase: Email = test@example.com
🔥 Firebase: GDPR Consent = true
🔥 Firebase: Document keys = [name, email, phone, company, vehicle_data, cae_results, created_at, gdpr_consent, gdpr_consent_date, timestamp, status, source]
✅ Firebase: Lead saved successfully! Doc ID = ABC123xyz456
```

**If Error**:
```
❌ Firebase Error: FirebaseError: Missing or insufficient permissions
❌ Error Type: FirebaseException
❌ Full Error: [cloud_firestore/permission-denied] ...
```

### Step 4: Verify in Firebase Console

After successful registration:
1. **Refresh Firebase Console**
2. **Check `/leads` collection** 
3. **Should see new document** with user registration data

## Troubleshooting

### If You See Permission Denied

The security rules might need adjustment. Try this simpler version:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /leads/{leadId} {
      allow create: if true;  // Temporarily allow all creates
      allow read, update, delete: if false;
    }
  }
}
```

### If You See Network Errors

Check Firebase configuration:
```bash
# Verify firebase_options.dart has correct credentials
grep "apiKey" lib/firebase_options.dart
grep "projectId" lib/firebase_options.dart
```

### If Success Message Shows But No Document

The write might be succeeding but the document isn't appearing in the Firebase Console UI. Check via MongoDB API:

```bash
curl http://localhost:5062/api/leads/count
curl http://localhost:5062/api/leads/recent
```

## Next Actions Required

1. **Test the registration flow** in the live app
2. **Check browser console** for Firebase debug logs
3. **Share screenshot** of console output after submitting form
4. **Verify** if new document appears in `/leads` collection

Once we see the actual Firebase response (success or error), I can:
- ✅ Fix security rules if permission denied
- ✅ Adjust data structure if validation fails
- ✅ Confirm successful writes and data visibility
