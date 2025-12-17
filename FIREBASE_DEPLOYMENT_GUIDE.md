# Firebase Deployment Guide - CAE Express Web

## ✅ Current Status

- ✅ Flutter web app built successfully
- ✅ Firebase configuration files created (`.firebaserc`, `firebase.json`)
- ✅ Code pushed to GitHub: https://github.com/travisedwarddayton-ui/mycaeproject
- ⏳ Ready for Firebase deployment

---

## 🚀 Option 1: Quick Deploy via Firebase Console (Recommended)

### Steps:

1. **Go to Firebase Console**
   - Visit: https://console.firebase.google.com/
   - Sign in with your Google account

2. **Create/Select Project**
   - Click "Add project" or select existing `cae-express-tra020`
   - If creating new:
     - Name: `cae-express-tra020`
     - Disable Google Analytics (optional for now)
     - Click "Create project"

3. **Enable Firebase Hosting**
   - In project dashboard, click "Hosting" in left sidebar
   - Click "Get started"
   - Follow the setup wizard (we already have the files configured)

4. **Deploy from your local machine**
   ```bash
   # Install Firebase CLI (if not already installed)
   npm install -g firebase-tools
   
   # Login to Firebase
   firebase login
   
   # Navigate to your project
   cd /path/to/mycaeproject
   
   # Deploy
   firebase deploy --only hosting
   ```

5. **Get your live URL**
   - After deployment completes, you'll see:
     ```
     ✔  Deploy complete!
     
     Project Console: https://console.firebase.google.com/project/cae-express-tra020/overview
     Hosting URL: https://cae-express-tra020.web.app
     ```

---

## 🚀 Option 2: Deploy via GitHub Actions (Automated)

### Setup Steps:

1. **Get Firebase Service Account Key**
   - Go to: https://console.firebase.google.com/project/cae-express-tra020/settings/serviceaccounts/adminsdk
   - Click "Generate new private key"
   - Save the JSON file securely

2. **Add to GitHub Secrets**
   - Go to: https://github.com/travisedwarddayton-ui/mycaeproject/settings/secrets/actions
   - Click "New repository secret"
   - Name: `FIREBASE_SERVICE_ACCOUNT_CAE_EXPRESS_TRA020`
   - Value: Paste the entire JSON content from step 1
   - Click "Add secret"

3. **Create GitHub Actions Workflow**
   Create `.github/workflows/firebase-deploy.yml`:
   ```yaml
   name: Deploy to Firebase Hosting

   on:
     push:
       branches:
         - main
     workflow_dispatch:

   jobs:
     build_and_deploy:
       runs-on: ubuntu-latest
       
       steps:
         - name: Checkout code
           uses: actions/checkout@v4
         
         - name: Setup Flutter
           uses: subosito/flutter-action@v2
           with:
             flutter-version: '3.24.0'
             channel: 'stable'
         
         - name: Get dependencies
           run: flutter pub get
         
         - name: Build web
           run: flutter build web --release
         
         - name: Deploy to Firebase
           uses: FirebaseExtended/action-hosting-deploy@v0
           with:
             repoToken: '${{ secrets.GITHUB_TOKEN }}'
             firebaseServiceAccount: '${{ secrets.FIREBASE_SERVICE_ACCOUNT_CAE_EXPRESS_TRA020 }}'
             channelId: live
             projectId: cae-express-tra020
   ```

4. **Push and Deploy**
   ```bash
   git add .github/workflows/firebase-deploy.yml
   git commit -m "feat: Add Firebase auto-deployment workflow"
   git push origin main
   ```

5. **Monitor Deployment**
   - Go to: https://github.com/travisedwarddayton-ui/mycaeproject/actions
   - Watch the deployment progress
   - Get URL from deployment logs

---

## 🚀 Option 3: Deploy from Sandbox (Manual)

Since Firebase CLI requires interactive authentication which isn't available in sandbox, you'll need to:

1. **Generate Firebase Token** (on your local machine)
   ```bash
   firebase login:ci
   ```
   - This will open browser and generate a token
   - Copy the token (looks like: `1//0eXxxx...`)

2. **Set Token in Sandbox** (hypothetically)
   ```bash
   export FIREBASE_TOKEN="your_token_here"
   firebase deploy --only hosting --token "$FIREBASE_TOKEN"
   ```

---

## 🌐 Expected URLs After Deployment

- **Production**: `https://cae-express-tra020.web.app`
- **Alternative**: `https://cae-express-tra020.firebaseapp.com`
- **Custom Domain** (optional): Can be configured in Firebase Console

---

## 📁 Current Firebase Configuration

### `.firebaserc`
```json
{
  "projects": {
    "default": "cae-express-tra020"
  }
}
```

### `firebase.json`
```json
{
  "hosting": {
    "public": "build/web",
    "ignore": [
      "firebase.json",
      "**/.*",
      "**/node_modules/**"
    ],
    "rewrites": [
      {
        "source": "**",
        "destination": "/index.html"
      }
    ],
    "headers": [
      {
        "source": "**/*.@(js|css|woff|woff2|ttf|eot|svg|png|jpg|jpeg|gif|ico)",
        "headers": [
          {
            "key": "Cache-Control",
            "value": "max-age=31536000"
          }
        ]
      },
      {
        "source": "/",
        "headers": [
          {
            "key": "Cache-Control",
            "value": "no-cache, no-store, must-revalidate"
          }
        ]
      }
    ]
  }
}
```

---

## 🔧 Troubleshooting

### Issue: "Project not found"
**Solution**: Create the Firebase project first via console

### Issue: "Authentication required"
**Solution**: Run `firebase login` on your local machine

### Issue: "Build failed"
**Solution**: 
```bash
flutter clean
flutter pub get
flutter build web --release
```

### Issue: "No index.html found"
**Solution**: Verify `firebase.json` points to `build/web` directory

---

## 📊 What Gets Deployed

Your deployed app includes:
- ✅ Flutter web application (compiled to JavaScript)
- ✅ Material Design 3 UI with dark mode
- ✅ PDF upload and processing
- ✅ CAE eligibility validation
- ✅ Results export (PDF/CSV)
- ✅ 8 sample ITV PDFs for testing
- ✅ Responsive mobile/desktop layout

---

## 🎯 Next Steps After Deployment

1. **Test the Live URL**
   - Click "Cargar PDFs de ejemplo" to test with samples
   - Upload custom ITV PDFs
   - Test export functionality

2. **Configure Custom Domain** (Optional)
   - Firebase Console → Hosting → Connect domain
   - Add your domain (e.g., `cae.yourdomain.com`)
   - Follow DNS verification steps

3. **Enable Analytics** (Optional)
   - Firebase Console → Analytics
   - Track user engagement and PDF uploads

4. **Set Up Backend API** (If needed)
   - Deploy Flask backend to Cloud Run or App Engine
   - Update Flutter app with API endpoint
   - Enable CORS for your Firebase domain

---

## 📞 Support

- **Firebase Documentation**: https://firebase.google.com/docs/hosting
- **GitHub Actions Docs**: https://docs.github.com/en/actions
- **Flutter Web Docs**: https://docs.flutter.dev/platform-integration/web

---

## ✅ Deployment Checklist

- [x] Flutter web build created
- [x] Firebase config files added
- [x] Code pushed to GitHub
- [ ] Firebase project created
- [ ] Firebase CLI authenticated
- [ ] App deployed to Firebase Hosting
- [ ] Live URL verified and tested
- [ ] Custom domain configured (optional)

---

**Ready to Deploy!** 🚀

Follow **Option 1** for the quickest deployment, or **Option 2** for automated deployments on every push.

Your app URL will be: **`https://cae-express-tra020.web.app`**
