# 🔧 CACHE BUSTING & DIAGNOSTIC TEST INSTRUCTIONS

## Build Version: 20251212-110441

---

## ⚠️ CRITICAL: Browser Cache Issue

**Problem**: Your browser is loading OLD cached JavaScript files.

**Evidence**: The debug logs I added (`🔍 DEBUG: redirectResult structure`) are NOT appearing in your console, even though they're in the compiled code.

---

## 🎯 Step-by-Step Cache Clearing

### **Method 1: Hard Refresh (Recommended)**

1. **Open the app**: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
2. **Open DevTools**: Press `F12` or `Cmd+Option+I` (Mac)
3. **Open Network tab**: Click "Network" in DevTools
4. **Enable "Disable cache"**: Check the "Disable cache" checkbox at the top
5. **Hard reload**: Right-click refresh button → "Empty Cache and Hard Reload"
6. **Alternative**: Press `Cmd+Shift+R` (Mac) or `Ctrl+Shift+R` (Windows)

---

### **Method 2: Manual Cache Clear (If Method 1 Doesn't Work)**

1. **Open DevTools**: Press `F12`
2. **Go to Application tab**: Click "Application" in DevTools
3. **Clear Storage**:
   - Click "Storage" in left sidebar
   - Click "Clear site data" button
4. **Verify**: Check that these are cleared:
   - ✅ Local storage
   - ✅ Session storage
   - ✅ Cache storage
   - ✅ IndexedDB
5. **Close and reopen browser**: Complete cache clear
6. **Reload app**: Navigate to URL again

---

### **Method 3: Incognito/Private Mode (Guaranteed Fresh)**

1. **Open Incognito**: `Cmd+Shift+N` (Mac) or `Ctrl+Shift+N` (Windows)
2. **Navigate**: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
3. **Test**: This WILL use the new code (no cache)

---

## 🔍 Verify Cache is Cleared

After clearing cache, you should see **NEW diagnostic logs**:

### **JavaScript Bridge - NEW Logs** (after clearing cache):
```javascript
🔍 DIAGNOSTIC: userData structure before returning to Flutter:
   userData keys: [uid, email, name, photoUrl, state, google_profile]
   google_profile type: object
   google_profile keys: [sub, email, email_verified, name, given_name, ...]
   google_profile value: {"sub":"...","email":"...","name":"..."}
```

### **Flutter - NEW Logs** (after clearing cache):
```dart
🔍 DEBUG: redirectResult structure:
   Keys: [uid, email, name, photoUrl, state, google_profile]
   google_profile type: _LinkedHashMap<String, dynamic>  ← OR JsObject
   google_profile value: {sub: ..., email: ...}
```

---

## 🎯 What These Logs Will Reveal

### **JavaScript Side** (userData before sending to Flutter):
- ✅ `userData keys`: Should include `google_profile`
- ✅ `google_profile type`: Should be `object`
- ✅ `google_profile keys`: Should list 15-20 OpenID Connect fields
- ✅ `google_profile value`: Should show JSON with user data

### **Flutter Side** (redirectResult after receiving from JS):
- 🔍 `redirectResult keys`: Does it include `google_profile`?
- 🔍 `google_profile type`: Is it `Map`, `JsObject`, or `Null`?
- 🔍 `google_profile value`: What's the actual content?

---

## 🧪 Test Scenario

### **Step 1: Verify Build Version**
```
Navigate to: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai/VERSION.txt
Expected: 20251212-110441
If different: Server not updated, wait a moment and retry
```

### **Step 2: Clear Cache**
Use one of the 3 methods above.

### **Step 3: Load Home Page**
```
URL: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
Action: Just load the page, don't interact yet
Expected Console Logs:
  - ✅ Firebase SDK loaded
  - ✅ Google Auth Bridge loaded
  - ✅ Firebase initialized
```

### **Step 4: Check for Auth Redirect**
```
Expected: App checks for existing authentication
Console should show:
  - "🔍 Checking for Google Auth redirect result..."
  - "🔍 DIAGNOSTIC: userData structure before returning to Flutter:"  ← NEW!
  - "🔍 DEBUG: redirectResult structure:"  ← NEW!
```

---

## 📋 What to Look For

### **Scenario A: Both Logs Appear**
```
✅ JavaScript: userData has google_profile
✅ Flutter: redirectResult has google_profile
🔍 Check: What's the Flutter type? (Map vs JsObject)
```

### **Scenario B: Only JavaScript Log Appears**
```
✅ JavaScript: userData has google_profile
❌ Flutter: No debug log shown
Problem: Flutter code not receiving/processing the data
```

### **Scenario C: Neither Log Appears**
```
❌ Still using cached JavaScript
Solution: Try Method 3 (Incognito) or wait and retry
```

---

## 🚀 Current Changes Deployed

### **JavaScript Bridge** (`web/google_auth_bridge.js`):
```javascript
// ADDED: Explicit diagnostic logging before resolve()
console.log('🔍 DIAGNOSTIC: userData structure before returning to Flutter:');
console.log('   userData keys:', Object.keys(userData));
console.log('   google_profile type:', typeof userData.google_profile);
console.log('   google_profile keys:', userData.google_profile ? Object.keys(userData.google_profile) : 'null');
console.log('   google_profile value:', JSON.stringify(userData.google_profile, null, 2).substring(0, 200));
```

### **Flutter Code** (`lib/screens/auth_check_screen.dart`):
```dart
// ADDED: Explicit diagnostic logging before type cast
if (kDebugMode) {
  debugPrint('\n🔍 DEBUG: redirectResult structure:');
  debugPrint('   Keys: ${redirectResult.keys.toList()}');
  debugPrint('   google_profile type: ${redirectResult['google_profile'].runtimeType}');
  debugPrint('   google_profile value: ${redirectResult['google_profile']}');
}
```

### **Build Output**:
- ✅ JavaScript bridge copied to: `build/web/google_auth_bridge.js`
- ✅ Flutter web built: `build/web/main.dart.js`
- ✅ Version marker: `build/web/VERSION.txt` = `20251212-110441`

---

## 🎯 Expected Outcome

### **IF Cache Cleared Successfully**:

You will see **TWO NEW diagnostic blocks** in the console:

1. **JavaScript Diagnostic** (from google_auth_bridge.js):
```
🔍 DIAGNOSTIC: userData structure before returning to Flutter:
   userData keys: Array(6) [uid, email, name, photoUrl, state, google_profile]
   google_profile type: object
   google_profile keys: Array(20) [sub, email, email_verified, name, given_name, ...]
   google_profile value: {
     "sub": "106849...",
     "email": "travis...",
     ...
   }
```

2. **Flutter Diagnostic** (from main.dart.js):
```
🔍 DEBUG: redirectResult structure:
   Keys: [uid, email, name, photoUrl, state, google_profile]
   google_profile type: _LinkedHashMap<String, dynamic>  ← OR JsObject
   google_profile value: {sub: 106849..., email: travis...}
```

---

## ⚠️ If You Still Don't See New Logs

### **Problem**: Aggressive browser caching

### **Nuclear Option**:
1. **Close ALL browser tabs**
2. **Clear ALL browsing data**:
   - Chrome: `chrome://settings/clearBrowserData`
   - Select "All time"
   - Check ALL boxes
   - Clear data
3. **Restart browser completely**
4. **Use Incognito mode first**: Guaranteed no cache
5. **Navigate to app again**

---

## 📊 Debugging Checklist

- [ ] Verified build version: `/VERSION.txt` shows `20251212-110441`
- [ ] Cleared browser cache using one of 3 methods
- [ ] Opened DevTools and checked Console tab
- [ ] Loaded app home page
- [ ] Saw "🔍 DIAGNOSTIC: userData structure" log (JavaScript)
- [ ] Saw "🔍 DEBUG: redirectResult structure" log (Flutter)
- [ ] Captured full console output
- [ ] Ready to report findings

---

## 🎉 Once You See the New Logs

**SHARE THE OUTPUT** - specifically these lines:

```
🔍 DIAGNOSTIC: userData structure before returning to Flutter:
   userData keys: ???
   google_profile type: ???
   google_profile keys: ???

🔍 DEBUG: redirectResult structure:
   Keys: ???
   google_profile type: ???
   google_profile value: ???
```

**This will reveal exactly where the data is lost in the JavaScript → Flutter handoff!**
