# Firebase Service Account Key Required

To enable **REAL DATABASE PERSISTENCE**, we need a Firebase Service Account JSON key file.

## How to Get Your Firebase Service Account Key:

1. Go to **Firebase Console**: https://console.firebase.google.com/
2. Select your project: **`cae-express-tra020`**
3. Click the ⚙️ **gear icon** → **Project settings**
4. Go to the **Service accounts** tab
5. Click **"Generate new private key"**
6. Click **"Generate key"** to download the JSON file

## Where to Place the Key:

Save the downloaded JSON file as:
```
/home/user/flutter_app_tra020/backend/firebase-key.json
```

## Alternative: Provide MongoDB Atlas Connection String

If you prefer MongoDB Atlas (cloud database):
```
export MONGODB_URI="mongodb+srv://username:password@cluster.mongodb.net/cae_checker?retryWrites=true&w=majority"
```

---

**Once you provide either Firebase key or MongoDB URI, the database will be FULLY FUNCTIONAL.**
