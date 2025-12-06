# Quick Test Guide - Google Sign-In Issue

## 🎯 Goal
Determine WHY the Google Sign-In button shows an orange footer instead of working.

## 📋 Test Steps

### Step 1: Open the App
```
https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
```

### Step 2: Open Browser Developer Console
- **Chrome/Edge**: Press `F12` or `Ctrl+Shift+J` (Windows) / `Cmd+Option+J` (Mac)
- **Firefox**: Press `F12` or `Ctrl+Shift+K` (Windows) / `Cmd+Option+K` (Mac)
- **Safari**: `Cmd+Option+C`

### Step 3: Clear Console
Click the 🗑️ (trash/clear) icon in the console to start fresh

### Step 4: Prepare Test
1. Upload a PDF (any ITV report)
2. Wait for results
3. Click "Reclamar Mi Dinero"
4. Accept GDPR checkbox (✅ must be checked!)

### Step 5: Click Google Button
Click **"Continuar con Google"** button

### Step 6: Observe Console Output

**EXPECTED OUTPUT** (if logging is working):
```
🟢 ====================================
🟢 GOOGLE SIGN-IN BUTTON CLICKED
🟢 ====================================
🔍 Step 1: Checking GDPR consent...
   GDPR agreed: true
✅ GDPR accepted - proceeding
🔍 Step 2: Setting loading state...
✅ Loading state set
🔍 Step 3: Creating GoogleAuthService instance...
✅ GoogleAuthService created
🔍 Step 4: Calling signInWithGoogle()...
   This should trigger Firebase popup
🔵 ====================================
🔵 GoogleAuthService.signInWithGoogle() CALLED
🔵 ====================================
🔍 Platform check: kIsWeb = true
🌐 WEB PLATFORM DETECTED
🔍 Step 1: Getting FirebaseAuth instance...
🔍 Step 2: Creating GoogleAuthProvider...
✅ GoogleAuthProvider created
🔍 Step 3: Adding scopes to provider...
✅ Scopes added: email, profile
🔍 Step 4: Checking if Firebase Auth is available...
   Firebase.apps.length: 1
🔍 Step 5: Calling _auth.signInWithPopup()...
   THIS SHOULD OPEN GOOGLE POPUP WINDOW
```

**WHAT TO LOOK FOR**:
1. ✅ **All green messages appear** → Code is running
2. ❌ **Stops at a specific step** → That's the failure point
3. ❌ **Error message with "popup_blocked_by_browser"** → Popup blocker issue
4. ❌ **No output at all** → Button event not firing
5. ✅ **"✅ Firebase sign-in successful!"** → It works!

### Step 7: Screenshot Console
Take a screenshot of the entire console output and share it

### Step 8: Run Manual Tests
Copy-paste these commands **one at a time** into the console:

#### Test A: Check Popup Blocker
```javascript
window.open('about:blank', '_blank') ? console.log('✅ Popups ALLOWED') : console.error('❌ Popups BLOCKED');
```

**Expected**: `✅ Popups ALLOWED`  
**If you see**: `❌ Popups BLOCKED` → Browser is blocking popups

#### Test B: Test Direct Firebase Popup
```javascript
firebase.auth().signInWithPopup(new firebase.auth.GoogleAuthProvider())
  .then(result => console.log('✅ Direct popup SUCCESS:', result.user.email))
  .catch(error => console.error('❌ Direct popup FAILED:', error));
```

**Expected**: Google popup appears, you sign in, then see `✅ Direct popup SUCCESS: travisedwarddayton@gmail.com`  
**If popup doesn't appear**: Popup blocker is blocking it  
**If error appears**: Firebase configuration issue

#### Test C: Check Firebase Initialization
```javascript
console.log('Firebase apps:', firebase.apps.length);
console.log('Firebase Auth:', firebase.auth());
console.log('Current user:', firebase.auth().currentUser);
```

**Expected**:
```
Firebase apps: 1
Firebase Auth: [object Object]
Current user: null
```

---

## 🚨 Common Issues & Solutions

### Issue 1: Popup Blocker
**Symptoms**: Button click → nothing happens → orange footer  
**Console shows**: No popup window appears  
**Solution**: Allow popups for this site, or we'll implement redirect flow

**How to allow popups**:
- **Chrome**: Click 🚫 icon in address bar → "Always allow popups from this site"
- **Firefox**: Click ⓘ icon → "Permissions" → "Open pop-up windows" → "Allow"
- **Safari**: Safari menu → "Preferences" → "Websites" → "Pop-up Windows" → Allow

### Issue 2: Firebase Not Initialized
**Symptoms**: Error at "Step 1: Getting FirebaseAuth instance"  
**Console shows**: `Firebase.apps.length: 0`  
**Solution**: Check that Firebase initialized in HTML (should see `✅ Firebase initialized in HTML`)

### Issue 3: Code Not Running
**Symptoms**: No console output after clicking button  
**Console shows**: Nothing  
**Solution**: Rebuild Flutter app (the verbose logging might not be deployed)

### Issue 4: Network Error
**Symptoms**: Error at "Step 5: Calling _auth.signInWithPopup()"  
**Console shows**: Network error or CORS error  
**Solution**: Check internet connection, verify Firebase config

---

## 📤 What to Share

Please share:

1. **Full console screenshot** after clicking "Continuar con Google"
2. **Results of Test A** (popup blocker test)
3. **Results of Test B** (direct Firebase popup test)
4. **Description of what you see** (does a popup window appear? what does it show?)
5. **Browser name and version** (e.g., Chrome 131, Firefox 133)

---

## 🎯 What This Will Tell Us

Based on the console output, I'll know:

- **If popup blocker is the issue** → Implement redirect flow
- **If Firebase isn't initialized** → Fix initialization
- **If code isn't running** → Rebuild and redeploy
- **If specific step fails** → Fix that exact step
- **If everything works** → Check why orange footer appears

This methodical approach will give us the EXACT fix needed, no more guessing!
