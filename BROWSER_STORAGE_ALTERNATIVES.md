# 🔒 Browser Storage Alternatives for Google Auth Redirect

## Goal: Prevent Data Loss During Account Creation (No Additional Databases)

You want to keep vehicle_data and cae_results safe during the Google Sign-In redirect **without adding backend storage**.

---

## 🎯 Best Solution: OAuth State Parameter

### **✅ Recommended: Use Firebase OAuth `state` Parameter**

**How it works:**
1. Before redirect, encode data into a `state` string
2. Pass `state` to Firebase signInWithRedirect
3. Google preserves `state` during OAuth flow
4. Firebase returns `state` in redirect result
5. Decode data from `state` after redirect

**Advantages:**
- ✅ **Guaranteed preservation** - Google OAuth spec ensures state is returned
- ✅ **No browser storage** - Data travels through OAuth flow
- ✅ **No database needed** - Completely client-side
- ✅ **Works in incognito mode** - Not affected by browser settings
- ✅ **No quota limits** - Reasonable size (few KB) is fine
- ✅ **Cross-tab safe** - Each auth flow has its own state

**Limitations:**
- ⚠️ **Size limit**: ~2KB recommended (OAuth URL length)
- ⚠️ **URL visible**: State appears in redirect URL (not secret data)
- ⚠️ **Encoding required**: Must be URL-safe

---

## 💻 Implementation Example

### **Step 1: Encode Data Before Redirect**

```dart
// lib/screens/auth_screen.dart

Future<void> _signInWithGoogle() async {
  // Prepare data to preserve
  final dataToPreserve = {
    'vehicle_data': widget.vehicleData ?? {},
    'cae_results': widget.caeResults ?? {},
    'gdpr_consent': true,
    'timestamp': DateTime.now().millisecondsSinceEpoch,
  };
  
  // Encode to JSON then Base64 (URL-safe)
  final jsonString = jsonEncode(dataToPreserve);
  final base64State = base64UrlEncode(utf8.encode(jsonString));
  
  print('📦 Encoded state length: ${base64State.length} bytes');
  
  // Pass state to Google Sign-In
  final authService = GoogleAuthService();
  await authService.signInWithGoogle(state: base64State);
}
```

### **Step 2: Modify JavaScript Bridge to Accept State**

```javascript
// web/google_auth_bridge.js

signIn: function(stateData) {
  console.log('🌐 Google Auth Bridge: Starting sign-in with state...');
  console.log('   State length:', stateData ? stateData.length : 0);
  
  return new Promise((resolve, reject) => {
    if (typeof firebase === 'undefined') {
      reject(new Error('Firebase SDK not loaded'));
      return;
    }
    
    try {
      const provider = new firebase.auth.GoogleAuthProvider();
      provider.addScope('email');
      provider.addScope('profile');
      
      // Set custom OAuth parameters with state
      if (stateData) {
        provider.setCustomParameters({
          'state': stateData
        });
      }
      
      console.log('🔍 Calling signInWithRedirect with state...');
      firebase.auth().signInWithRedirect(provider)
        .then(() => {
          console.log('✅ Redirect initiated with state preserved');
          resolve({ redirecting: true });
        })
        .catch(error => {
          console.error('❌ Redirect error:', error);
          reject(error);
        });
        
    } catch (error) {
      reject(error);
    }
  });
}
```

### **Step 3: Retrieve State After Redirect**

```javascript
// web/google_auth_bridge.js

getRedirectResult: function() {
  console.log('🔍 Checking redirect result with state...');
  
  return new Promise((resolve, reject) => {
    firebase.auth().getRedirectResult()
      .then(result => {
        if (result.user) {
          console.log('✅ User signed in successfully');
          
          // Get state from URL parameters
          const urlParams = new URLSearchParams(window.location.search);
          const state = urlParams.get('state');
          
          console.log('📦 Retrieved state:', state ? state.substring(0, 50) + '...' : 'null');
          
          const userData = {
            uid: result.user.uid,
            email: result.user.email || '',
            name: result.user.displayName || 'Usuario Google',
            photoUrl: result.user.photoURL || '',
            state: state  // ← Return state with user data
          };
          
          resolve(userData);
        } else {
          // Check currentUser fallback
          const currentUser = firebase.auth().currentUser;
          if (currentUser) {
            // Still try to get state from URL
            const urlParams = new URLSearchParams(window.location.search);
            const state = urlParams.get('state');
            
            const userData = {
              uid: currentUser.uid,
              email: currentUser.email || '',
              name: currentUser.displayName || 'Usuario Google',
              photoUrl: currentUser.photoURL || '',
              state: state
            };
            
            resolve(userData);
          } else {
            resolve(null);
          }
        }
      })
      .catch(error => {
        reject(error);
      });
  });
}
```

### **Step 4: Decode State in Flutter**

```dart
// lib/screens/home_screen.dart

Future<void> _checkGoogleAuthRedirectResult() async {
  try {
    final bridge = GoogleAuthWebBridge();
    final userData = await bridge.checkRedirectResult();
    
    if (userData != null) {
      print('✅ Got user data from redirect');
      
      // Decode state parameter
      final base64State = userData['state'];
      if (base64State != null && base64State.isNotEmpty) {
        print('📦 Decoding state parameter...');
        
        try {
          // Decode Base64 → JSON
          final jsonString = utf8.decode(base64Url.decode(base64State));
          final preservedData = jsonDecode(jsonString) as Map<String, dynamic>;
          
          print('✅ State decoded successfully!');
          print('   Keys: ${preservedData.keys}');
          
          final vehicleData = preservedData['vehicle_data'] as Map<String, dynamic>?;
          final caeResults = preservedData['cae_results'] as Map<String, dynamic>?;
          final gdprConsent = preservedData['gdpr_consent'] as bool?;
          
          if (vehicleData != null && caeResults != null && gdprConsent == true) {
            print('✅ All data recovered from state parameter!');
            await _saveGoogleAuthLead(userData, vehicleData, caeResults);
          } else {
            print('⚠️ Incomplete data in state parameter');
          }
          
        } catch (decodeError) {
          print('❌ Error decoding state: $decodeError');
          // Fallback to localStorage if state decode fails
          _tryLocalStorageFallback(userData);
        }
        
      } else {
        print('⚠️ No state parameter found, trying localStorage...');
        _tryLocalStorageFallback(userData);
      }
    }
  } catch (e) {
    print('❌ Error: $e');
  }
}

void _tryLocalStorageFallback(Map<String, String> userData) {
  // Keep existing localStorage logic as backup
  final storage = html.window.localStorage;
  final vehicleDataJson = storage['pending_google_auth_vehicle_data'];
  final caeResultsJson = storage['pending_google_auth_cae_results'];
  // ... existing code
}
```

---

## 🔄 Alternative Browser Storage Options

### **2. IndexedDB (More Robust than localStorage)**

**Advantages:**
- ✅ **Larger capacity**: ~50MB+ (browser-dependent)
- ✅ **Better persistence**: Less likely to be cleared
- ✅ **Async API**: Non-blocking
- ✅ **Structured data**: No JSON serialization needed

**Disadvantages:**
- ❌ **Still affected by incognito mode**
- ❌ **More complex API**
- ❌ **Requires async operations**

**Use case**: If OAuth state is too small for your data

**Dart Implementation:**
```dart
// Use 'indexed_db' package or dart:html indexedDB API
import 'dart:html' as html;
import 'dart:indexed_db' as idb;

Future<void> saveToIndexedDB(Map<String, dynamic> data) async {
  final db = await html.window.indexedDB!.open('cae_express_storage', 
    version: 1,
    onUpgradeNeeded: (e) {
      final db = e.target.result as idb.Database;
      db.createObjectStore('pending_auth');
    }
  );
  
  final transaction = db.transaction('pending_auth', 'readwrite');
  final store = transaction.objectStore('pending_auth');
  await store.put(data, 'google_auth_data');
  await transaction.completed;
}
```

---

### **3. SessionStorage (Tab-Specific)**

**Advantages:**
- ✅ **Same API as localStorage**
- ✅ **Tab-isolated**: No cross-tab confusion
- ✅ **Survives redirects** (within same tab)

**Disadvantages:**
- ❌ **Cleared when tab closes**
- ❌ **Still affected by incognito mode**
- ❌ **Same 5-10MB limit as localStorage**

**Dart Implementation:**
```dart
import 'dart:html' as html;

// Write before redirect
html.window.sessionStorage['pending_google_auth_vehicle_data'] = jsonEncode(data);

// Read after redirect
final data = html.window.sessionStorage['pending_google_auth_vehicle_data'];
```

---

### **4. Cache API (Service Worker)**

**Advantages:**
- ✅ **Very persistent**: Survives browser restarts
- ✅ **Large capacity**: Similar to IndexedDB
- ✅ **Offline-first design**

**Disadvantages:**
- ❌ **Requires Service Worker setup**
- ❌ **Complex implementation**
- ❌ **HTTPS required**

**Not recommended** for this use case (too complex)

---

### **5. URL Fragment / Hash (Simple but Visible)**

**How it works:**
```javascript
// Before redirect
window.location.hash = '#vehicle_data=' + base64EncodedData;

// After redirect
const data = window.location.hash.substring(1);
```

**Advantages:**
- ✅ **Survives redirects**
- ✅ **No storage API needed**
- ✅ **Works in incognito mode**

**Disadvantages:**
- ❌ **Visible in URL** (user can see/modify)
- ❌ **Length limited** (URL length limits)
- ❌ **Not secure** (appears in browser history)

**Not recommended** for production (security/UX concerns)

---

## 📊 Comparison Matrix

| Method | Reliability | Size Limit | Incognito Safe | Complexity | Recommended |
|--------|-------------|------------|----------------|------------|-------------|
| **OAuth State** | ⭐⭐⭐⭐⭐ | ~2KB | ✅ Yes | 🟢 Low | ✅ **BEST** |
| localStorage | ⭐⭐⭐ | 5-10MB | ❌ No | 🟢 Low | ⚠️ Current |
| sessionStorage | ⭐⭐⭐ | 5-10MB | ❌ No | 🟢 Low | ⚠️ Same issues |
| IndexedDB | ⭐⭐⭐⭐ | 50MB+ | ❌ No | 🟡 Medium | ⚠️ If state too small |
| URL Hash | ⭐⭐⭐⭐ | ~2KB | ✅ Yes | 🟢 Low | ❌ Visible/insecure |
| Cache API | ⭐⭐⭐⭐⭐ | Large | ❌ No | 🔴 High | ❌ Overkill |

---

## 🎯 Recommended Solution

### **Use OAuth State Parameter + localStorage Fallback**

```dart
// Hybrid approach: Try state first, fallback to localStorage

Future<void> _signInWithGoogle() async {
  // Prepare data
  final data = {
    'vehicle_data': widget.vehicleData,
    'cae_results': widget.caeResults,
    'gdpr_consent': true,
  };
  
  // STRATEGY 1: OAuth State (primary)
  try {
    final jsonString = jsonEncode(data);
    final base64State = base64UrlEncode(utf8.encode(jsonString));
    
    if (base64State.length < 2000) {
      print('✅ Using OAuth state parameter (${base64State.length} bytes)');
      await authService.signInWithGoogle(state: base64State);
      return;
    } else {
      print('⚠️ State too large (${base64State.length} bytes), using localStorage');
    }
  } catch (e) {
    print('⚠️ State encoding failed, using localStorage: $e');
  }
  
  // STRATEGY 2: localStorage (fallback)
  final storage = html.window.localStorage;
  storage['pending_google_auth_vehicle_data'] = jsonEncode(widget.vehicleData);
  storage['pending_google_auth_cae_results'] = jsonEncode(widget.caeResults);
  
  await authService.signInWithGoogle();
}
```

---

## ✅ Why OAuth State is Best

1. **✅ Guaranteed by OAuth 2.0 Spec** - Google MUST return state parameter
2. **✅ Not affected by browser settings** - Not stored in browser
3. **✅ Works in incognito mode** - No local storage involved
4. **✅ Simple to implement** - Just Base64 encode/decode
5. **✅ No additional libraries** - Built into OAuth flow
6. **✅ Cross-platform** - Works on all browsers
7. **✅ Tab-safe** - Each auth flow has unique state

**The only limitation is size (~2KB)**, which should be fine for:
```json
{
  "vehicle_data": {
    "matricula": "3191MGK",
    "tipo": "FURGONETA", 
    "fecha_matriculacion": "2023-04-26"
  },
  "cae_results": {
    "TRA020": { "cae_anual": 59, ... },
    "TRA050": { "cae_anual": 1700, ... }
  },
  "gdpr_consent": true
}
```

**Typical size**: ~500-800 bytes encoded → Well under 2KB limit ✅

---

## 🚀 Implementation Priority

**Phase 1: Quick Win (1 hour)**
- ✅ Implement OAuth state parameter in JavaScript bridge
- ✅ Update Dart code to encode/decode state
- ✅ Test with typical vehicle data
- ✅ Keep localStorage as fallback

**Phase 2: Polish (30 mins)**
- ✅ Add size check (use state if < 2KB, else localStorage)
- ✅ Add error handling for decode failures
- ✅ Clean up localStorage after successful state decode

**Phase 3: Testing**
- ✅ Test in normal mode → Should use state parameter
- ✅ Test in incognito mode → Should use state parameter (works!)
- ✅ Test with large data → Should fallback to localStorage
- ✅ Test data recovery after redirect

---

## 📝 Summary

**Best solution**: **OAuth State Parameter**
- ✅ No database needed
- ✅ No localStorage issues
- ✅ Works in incognito mode
- ✅ Guaranteed by OAuth spec
- ✅ Simple to implement

**Want me to implement this now?** I can update the code to use OAuth state parameter as the primary method with localStorage as fallback.
