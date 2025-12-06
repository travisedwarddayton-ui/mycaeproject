# 🎯 Most Likely Issue: Domain Not Authorized

## The Problem

When you click "Iniciar sesión con Google", you probably see:
- A popup that opens and closes immediately, OR
- Error message: "Error al autenticar con Google"

In the browser console, you would see:
```
❌ Google Sign-In error: auth/unauthorized-domain
❌ Error message: This domain is not authorized to run this operation.
```

## Why This Happens

Firebase restricts which domains can use Google Sign-In for security. 
The sandbox domain is not in the default authorized list.

## The Fix (2 minutes)

### Step-by-Step Instructions:

1. **Go to Firebase Console**:
   https://console.firebase.google.com/

2. **Select your project**:
   Click on `cae-express-tra020`

3. **Go to Authentication**:
   Click "Authentication" in left sidebar

4. **Go to Settings**:
   Click the "Settings" tab at the top

5. **Find "Authorized domains"**:
   Scroll down to the "Authorized domains" section

6. **Click "Add domain"**:
   Click the blue "Add domain" button

7. **Enter the sandbox domain**:
   ```
   5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai
   ```

8. **Click "Add"**:
   Confirm by clicking the "Add" button

9. **Verify**:
   You should see the domain in the list with status "Enabled"

### After Adding Domain:

1. **Refresh the app**: Hard refresh (Ctrl+Shift+R / Cmd+Shift+R)
2. **Try Google Sign-In again**
3. **Google account picker should appear!** ✅

## Visual Guide

```
Firebase Console
├── Authentication (sidebar)
    ├── Sign-in method (tab) ← You've already enabled Google here ✅
    └── Settings (tab) ← Go here!
        └── Authorized domains (section)
            ├── localhost (default)
            ├── your-project.firebaseapp.com (default)
            └── [Click "Add domain"] ← Add sandbox domain here!
```

## Current Authorized Domains

By default, Firebase authorizes:
- ✅ `localhost` (for local development)
- ✅ `cae-express-tra020.firebaseapp.com` (Firebase hosting)

**Missing**:
- ❌ `5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai` (sandbox)

## How to Confirm This Is The Issue

Open debug page:
https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai/debug_firebase.html

Click "🔐 Test Google Sign-In" button.

If you see `auth/unauthorized-domain` error, this is definitely the issue!

## After Fix

Once domain is added, you should see:
```
✅ Google Sign-In successful!
👤 Name: Your Name
📧 Email: your.email@gmail.com
🆔 UID: abc123xyz...
```

And in the database:
```bash
curl -s http://localhost:5062/api/leads/recent | \
  jq '.leads[] | select(.auth_method == "google")'
```

Should show your REAL email, not `usuario@gmail.com`!
