# 🔧 Google Sign-In Not Working - Diagnostic & Fix Guide

## 📋 Current Status
- ✅ Google provider **ENABLED** in Firebase Console (confirmed from screenshot)
- ✅ Firebase configuration correct (`cae-express-tra020`)
- ✅ `firebase_auth` and `google_sign_in` packages installed
- ✅ Code implementation complete
- ❌ **Google Sign-In not working in app**

---

## 🔍 Most Likely Issues

### Issue #1: **Unauthorized Domain** (90% probability)
**Problem**: The sandbox domain is not authorized in Firebase Console

**Symptoms**:
- Error: `auth/unauthorized-domain`
- Popup opens but immediately closes
- Console error: "This domain is not authorized to run this operation"

**Solution**:
1. Go to **Firebase Console** → https://console.firebase.google.com/
2. Select project: **`cae-express-tra020`**
3. Go to **Authentication** → **Settings** → **Authorized domains**
4. Click **Add domain**
5. Add: `5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai`
6. Click **Save**

**Current sandbox domain**:
```
5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
```

---

### Issue #2: **Popup Blocked** (5% probability)
**Problem**: Browser is blocking the Google Sign-In popup

**Symptoms**:
- No popup appears
- Console error: `auth/popup-blocked`
- Browser shows "Popup blocked" notification

**Solution**:
- Allow popups for this domain in browser settings
- Click on the popup blocker icon in address bar
- Select "Always allow popups from this site"

---

### Issue #3: **OAuth Client ID Not Configured** (5% probability)
**Problem**: Web OAuth client not properly set up

**Symptoms**:
- Error: `auth/invalid-oauth-client-id`
- Firebase says "Client ID not found"

**Solution**:
1. Go to **Google Cloud Console** → https://console.cloud.google.com/
2. Select project: **`cae-express-tra020`**
3. Go to **APIs & Services** → **Credentials**
4. Find Web client (Auto-created by Google Service)
5. Edit **Authorized JavaScript origins**:
   - Add: `https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai`
6. Edit **Authorized redirect URIs**:
   - Add: `https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai/__/auth/handler`

---

## 🧪 Testing Tools

### Tool #1: Direct Firebase Test Page
**URL**: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai/test_google_signin.html

**What it does**:
- Tests Google Sign-In directly with Firebase JS SDK
- Shows detailed console logs
- Identifies exact error codes
- No Flutter interference

**How to use**:
1. Open the test page URL
2. Open browser console (F12)
3. Click "🚀 Test Google Sign-In" button
4. Watch for errors in the console output
5. Screenshot any error messages

---

### Tool #2: Browser Console Inspection
**In the main Flutter app**:
1. Open: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
2. Open Developer Tools (F12)
3. Go to **Console** tab
4. Upload PDF and complete registration flow
5. Click "Iniciar sesión con Google"
6. Watch console for errors:
   ```
   ❌ auth/unauthorized-domain
   ❌ auth/popup-blocked  
   ❌ auth/operation-not-allowed
   ❌ auth/invalid-oauth-client-id
   ```

---

## 🎯 Quick Fix Checklist

### Step 1: Authorize Domain (CRITICAL)
- [ ] Go to Firebase Console → Authentication → Settings
- [ ] Go to "Authorized domains" section
- [ ] Click "Add domain"
- [ ] Enter: `5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai`
- [ ] Click "Save"

### Step 2: Test with Test Page
- [ ] Open: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai/test_google_signin.html
- [ ] Click "Test Google Sign-In"
- [ ] Verify Google account picker appears
- [ ] Sign in with test account
- [ ] Check if successful

### Step 3: Test in Main App
- [ ] Open: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
- [ ] Upload ITV PDF (e.g., `1022LKX.pdf`)
- [ ] Complete registration flow
- [ ] Accept GDPR terms
- [ ] Click "Iniciar sesión con Google"
- [ ] Verify Google picker appears
- [ ] Sign in and verify data is saved

### Step 4: Verify Data Persistence
```bash
curl -s http://localhost:5062/api/leads/recent | jq '.leads[] | select(.auth_method == "google")'
```

Expected: Real email address (not `usuario@gmail.com`)

---

## 📸 What to Screenshot

If it's still not working, please provide:

1. **Browser console screenshot** when clicking Google Sign-In button
2. **Firebase Console screenshot** of:
   - Authentication → Sign-in method → Google (status)
   - Authentication → Settings → Authorized domains (list)
3. **Test page screenshot** after clicking "Test Google Sign-In"
4. **Any error popups** that appear

---

## 🔑 Expected Behavior (When Working)

### User Experience:
1. User clicks "Iniciar sesión con Google"
2. **Google account picker popup appears** (crucial!)
3. User selects their Google account
4. Google asks for permissions (email, profile)
5. User grants access
6. Popup closes automatically
7. User is redirected back to app
8. Success message: "¡Autenticación con Google exitosa!"
9. Data saved with real email address

### Console Logs (Success):
```
🔐 Auth Screen: Starting Google Sign-In...
🔐 Google Auth: Starting sign-in flow...
✅ Google Auth: User selected: john.smith@gmail.com
🔑 Google Auth: Got authentication tokens
🔥 Google Auth: Signing in to Firebase...
✅ Google Auth: Firebase sign-in successful!
   User ID: abc123xyz...
   Email: john.smith@gmail.com
   Name: John Smith
✅ Auth Screen: Got user data from Google:
   Name: John Smith
   Email: john.smith@gmail.com
   UID: abc123xyz...
🔥 Firebase: Lead saved successfully! Doc ID = 693def...
```

---

## 💡 Quick Debug Commands

```bash
# Check if proxy server is running
ps aux | grep proxy_server

# Check lead count
curl -s http://localhost:5062/api/leads/count

# View recent Google auth leads
curl -s http://localhost:5062/api/leads/recent | jq '.leads[] | select(.auth_method == "google") | {email, name, google_uid}'

# Check proxy logs for errors
tail -50 /home/user/flutter_app_tra020/proxy.log
```

---

## 🎯 Action Required

**Primary Action**: Add authorized domain in Firebase Console
**Priority**: HIGH
**Estimated Time**: 2 minutes
**Immediate Next Step**: Use test page to verify exact error

**Test page URL**: 
https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai/test_google_signin.html

This will tell us exactly what's wrong! 🔍
