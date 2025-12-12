# 🔍 DIAGNOSTIC REPORT: "google_profile not available"

## Issue Summary

**Symptom**: Flutter logs show `⚠️ google_profile not available` despite JavaScript bridge successfully extracting and returning google_profile data.

**Status**: Diagnostic logging added to identify data flow issue

---

## 📋 Log Analysis

### ✅ JavaScript Bridge (WORKING):

```javascript
✅ FALLBACK: ID Token extracted successfully!
✅ FALLBACK: Google Profile extracted
✅ FALLBACK: Returning COMPLETE currentUser data (with google_profile)
======================== REDIRECT RESULT CHECK END (FALLBACK SUCCESS) ========================
```

**Conclusion**: JavaScript **IS** successfully:
1. Extracting ID token
2. Building google_profile object
3. Returning it in userData

---

### ✅ Flutter Receives Data (WORKING):

```dart
✅ Redirect result found!
   Name: Travis Dayton
   Email: travisedwarddayton@gmail.com
   Has state: false
```

**Conclusion**: Flutter **IS** receiving the redirect result from JavaScript bridge.

---

### ❌ Flutter Reports Missing (PROBLEM):

```dart
✅ User session saved: travisedwarddayton@gmail.com
   ⚠️ google_profile not available
```

**Conclusion**: When `UserSessionService.saveUserSession()` is called, `googleProfile` parameter is `null`.

---

## 🎯 Root Cause Analysis

### **Problem Location**: Data Type Conversion

The issue is likely in how Flutter's `dart:js` interop converts JavaScript objects to Dart types.

### **JavaScript Returns**:
```javascript
{
  uid: "6fqFWDhvCcMWTKBUIU9cMt0HemD3",
  email: "travisedwarddayton@gmail.com",
  name: "Travis Dayton",
  state: null,
  google_profile: {
    sub: "...",
    email: "...",
    given_name: "...",
    // ... more fields
  }
}
```

### **Flutter Receives** (via dart:js):
```dart
Map<String, dynamic> redirectResult = {
  'uid': '6fqFWDhvCcMWTKBUIU9cMt0HemD3',
  'email': 'travisedwarddayton@gmail.com',
  'name': 'Travis Dayton',
  'state': null,
  'google_profile': ???  // ← Type conversion issue?
}
```

---

## 🔍 Possible Causes

### **Hypothesis 1: Nested Object Not Converted**
```dart
// JavaScript object → Dart conversion may fail for nested objects
final googleProfile = redirectResult['google_profile'] as Map<String, dynamic>?;
// Result: null (conversion failed)
```

### **Hypothesis 2: Empty Object Treated as Null**
```dart
// JavaScript: google_profile: {} (empty map)
// Dart: Interprets as null when casting
```

### **Hypothesis 3: Type Mismatch**
```dart
// JavaScript: google_profile is a JavaScript object
// Dart: Expects Map<String, dynamic>
// Cast fails silently → returns null
```

---

## 🔧 Diagnostic Changes Applied

### **File**: `lib/screens/auth_check_screen.dart`

**Added debug logging before type cast**:
```dart
// 🔍 DEBUG: Check what we actually received
if (kDebugMode) {
  debugPrint('\n🔍 DEBUG: redirectResult structure:');
  debugPrint('   Keys: ${redirectResult.keys.toList()}');
  debugPrint('   google_profile type: ${redirectResult['google_profile'].runtimeType}');
  debugPrint('   google_profile value: ${redirectResult['google_profile']}');
}

final googleProfile = redirectResult['google_profile'] as Map<String, dynamic>?;
```

**This will reveal**:
1. What keys are actually in `redirectResult`
2. The runtime type of `google_profile` field
3. The actual value before casting

---

## 🧪 Next Steps

### **Step 1: Clear Browser Cache**
```
1. Open DevTools (F12)
2. Application → Storage → Clear site data
3. Hard refresh (Ctrl+Shift+R)
```

### **Step 2: Reproduce Issue**
```
1. Navigate to app: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
2. Upload any PDF (e.g., 1022LKX.pdf)
3. Click "Sign in with Google"
4. Complete authentication
```

### **Step 3: Check Console Logs**
Look for new debug output:
```
🔍 DEBUG: redirectResult structure:
   Keys: [uid, email, name, state, google_profile]
   google_profile type: _LinkedHashMap<String, dynamic>  ← OR something else?
   google_profile value: {sub: ..., email: ...}          ← OR null?
```

---

## 🎯 Expected Outcomes

### **Scenario A: google_profile EXISTS but Wrong Type**
```
Keys: [uid, email, name, state, google_profile]
google_profile type: JsObject                  ← Not Map!
google_profile value: [object Object]          ← JavaScript object
```

**Fix**: Convert JsObject to Map using `dart:js_util`

### **Scenario B: google_profile is MISSING**
```
Keys: [uid, email, name, state]                ← No google_profile!
google_profile type: Null
google_profile value: null
```

**Fix**: JavaScript bridge not returning field (check promise resolution)

### **Scenario C: google_profile is Empty Object**
```
Keys: [uid, email, name, state, google_profile]
google_profile type: _LinkedHashMap
google_profile value: {}                       ← Empty!
```

**Fix**: Token extraction is failing, needs investigation

---

## 🚀 Deployment Status

- ✅ **Debug logging added**: `lib/screens/auth_check_screen.dart`
- ✅ **Build completed**: Flutter web rebuilt successfully
- ✅ **Server restarted**: Running with new debug build
- ✅ **Ready for testing**: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai

---

## 📊 Current Hypothesis

**MOST LIKELY**: The JavaScript bridge IS returning `google_profile`, but Flutter's `dart:js` interop is NOT properly converting the nested JavaScript object to a Dart `Map<String, dynamic>`.

**Why this is "trivial but problematic"**:
- JavaScript: Simple object assignment works
- Flutter Web: `dart:js` interop has quirks with nested objects
- Type conversion: May need explicit conversion using `dart:js_util`

---

## 💡 Potential Fixes

### **Fix 1: Explicit Type Conversion**
```dart
import 'dart:js_util' as js_util;

final googleProfileJs = redirectResult['google_profile'];
final googleProfile = googleProfileJs != null 
  ? Map<String, dynamic>.from(js_util.dartify(googleProfileJs) as Map)
  : null;
```

### **Fix 2: Convert in JavaScript Bridge**
```javascript
// Before returning userData, ensure google_profile is serializable
userData.google_profile = JSON.parse(JSON.stringify(google_profile));
resolve(userData);
```

### **Fix 3: Flatten Data Structure**
```javascript
// Instead of nested object, flatten to top-level fields
const userData = {
  uid: user.uid,
  email: user.email,
  // Flatten google_profile fields
  profile_given_name: google_profile.given_name,
  profile_family_name: google_profile.family_name,
  // ...
};
```

---

## 🎯 Action Required

**TEST WITH DEBUG LOGGING**:
1. Clear browser cache
2. Authenticate with Google
3. Check console for debug output
4. Report findings from `🔍 DEBUG: redirectResult structure:` logs

**This will tell us exactly where the data is lost!**
