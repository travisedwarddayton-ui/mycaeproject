# 🚀 QUICKSTART GUIDE - Gemini LLM Integration

## 📋 Prerequisites

- **Gemini API Key** (Get it: https://aistudio.google.com/app/apikey)
- Python 3.x with `google-generativeai`, `Flask` packages
- Flutter SDK (already configured in sandbox)

---

## ⚡ Quick Start (5 Steps)

### 1️⃣ Set API Key
```bash
export GEMINI_API_KEY="your-api-key-here"
```

### 2️⃣ Start Backend
```bash
cd /home/user/flutter_app_tra020/backend
./start_gemini_api.sh
```
*Server runs on port 5061*

### 3️⃣ Test Extraction
```bash
cd /home/user/flutter_app_tra020/backend
./test_9638KSG.sh
```
*Expected: "ARRIVA GALICIA SL" extracted successfully ✅*

### 4️⃣ Rebuild Flutter App
```bash
cd /home/user/flutter_app_tra020
rm -rf build/web .dart_tool/build_cache
flutter pub get
flutter build web --release
```

### 5️⃣ Serve Web App
```bash
cd /home/user/flutter_app_tra020
python3 -m http.server 5060 --directory build/web --bind 0.0.0.0 &
```
*Access at: http://[sandbox-url]:5060*

---

## 🧪 Test with Real PDF

1. Open Flutter web app
2. Upload `9638KSG.pdf`
3. Verify extraction results:
   - ✅ Matrícula: `9638KSG`
   - ✅ Titular: `ARRIVA GALICIA SL`
   - ✅ 15 ITV inspections
   - ✅ Calculations: Días entre, km ITV, km 1 año

---

## 🔧 Troubleshooting

### Backend won't start
```bash
# Check if API key is set
echo $GEMINI_API_KEY

# Manually start server
cd /home/user/flutter_app_tra020/backend
python3 api_server.py
```

### Flutter build fails
```bash
cd /home/user/flutter_app_tra020
flutter clean
flutter pub get
flutter analyze
flutter build web --release
```

### Port conflicts
```bash
# Kill existing services
lsof -ti:5060 | xargs -r kill -9  # Flutter web server
lsof -ti:5061 | xargs -r kill -9  # Gemini API server
```

---

## 📚 Full Documentation

- **GEMINI_INTEGRATION_SUMMARY.md** - Complete overview
- **backend/README_GEMINI_SETUP.md** - Backend setup guide
- **GEMINI_IMPLEMENTATION_COMPLETE.md** - Implementation details

---

## 🎯 Key Commands Reference

```bash
# Export API key
export GEMINI_API_KEY="your-key"

# Start Gemini backend
cd backend && ./start_gemini_api.sh

# Test extraction
cd backend && ./test_9638KSG.sh

# Rebuild Flutter app
flutter clean && flutter pub get && flutter build web --release

# Serve Flutter app
python3 -m http.server 5060 --directory build/web --bind 0.0.0.0 &

# Check running services
lsof -i :5060  # Flutter web
lsof -i :5061  # Gemini API

# View logs
tail -f backend/api_server.log
```

---

**Quick Support**: Check the full documentation files for detailed troubleshooting and architecture information.
