# Proxy Server Fix - Backend API Connectivity Restored

## 🐛 Problem Identified

When users tried to upload PDF files, the Flutter web app was displaying these errors in the browser console:

```
❌ HTTP error 501: Unsupported method ('POST')
❌ Gemini extraction failed for [filename].pdf
```

### Root Cause

The **wrong server was running on port 5060**:
- ❌ **Simple Python HTTP server** (only serves static files, returns 501 for POST)
- ✅ **Should be: Proxy server** (forwards `/api/*` requests to backend on port 5061)

### Why This Matters

The Flutter app architecture requires:
1. **Port 5060**: Proxy server serving Flutter web app + proxying API requests
2. **Port 5061**: Backend API (Gemini PDF extraction)
3. **Port 5062**: MongoDB API (lead storage)

When users uploaded PDFs:
- Flutter app sent: `POST http://localhost:5060/api/extract-pdf`
- Simple HTTP server received it but **only supports GET** → returned 501 error
- PDF extraction failed, no vehicle data, no CAE calculations, no lead storage

## ✅ Solution Applied

### 1. Stop Simple HTTP Server
```bash
lsof -ti:5060 | xargs -r kill -9
```

### 2. Start Proxy Server
```bash
cd /home/user/flutter_app_tra020
nohup python3 proxy_server.py > proxy.log 2>&1 &
```

### 3. Verify Proxy is Working
```bash
# Test health endpoint (should return backend response)
curl http://localhost:5060/api/health
# Returns: {"status": "healthy", "gemini_configured": true, ...}
```

## 🧪 Testing Results

### Server Status
✅ **Port 5060**: Proxy server running (serves web app + proxies API)
✅ **Port 5061**: Backend API healthy (Gemini PDF extraction)
✅ **Port 5062**: MongoDB API healthy (lead storage)

### API Connectivity
✅ `/api/health` → Returns backend health status
✅ `/api/extract-pdf` → Accepts multipart/form-data uploads
✅ CORS headers properly configured
✅ Requests forwarded to backend correctly

## 🔧 How Proxy Server Works

```python
# proxy_server.py handles three types of requests:

# 1. Static files (HTML, JS, CSS)
GET / → serve build/web/index.html

# 2. API requests (proxied to backend)
POST /api/extract-pdf → http://localhost:5061/api/extract-pdf
GET /api/health → http://localhost:5061/health

# 3. CORS preflight
OPTIONS /api/* → Allow cross-origin requests
```

### Key Features
- **Multipart uploads**: Forwards all headers (Content-Type, Content-Length, boundary)
- **Error handling**: Returns 502 with details if backend fails
- **CORS enabled**: Allows Flutter web app to make API calls
- **Logging**: Prints all proxied requests for debugging

## 📋 User Flow (Now Fixed)

1. **User uploads PDF** (`1022LKX.pdf`)
2. **Flutter app**: `POST /api/extract-pdf` with PDF bytes
3. **Proxy server**: Forwards to `http://localhost:5061/api/extract-pdf`
4. **Backend API**: Extracts vehicle data using Gemini LLM
   - Matricula: `1022LKX`
   - Tipo: `FURGONETA`
   - Fecha: `14/03/2022`
5. **Flutter app**: Calculates TRA050, TRA020, TRA010 results
6. **User clicks**: "Reclamar Mi Dinero"
7. **User accepts**: GDPR terms
8. **User submits**: Registration form
9. **Firebase**: Saves lead data to `/leads` collection ✅

## 🚀 Live Application

**URL**: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai

### Expected Behavior
✅ PDF upload works (no more 501 errors)
✅ Vehicle data extracted correctly
✅ CAE calculations displayed
✅ Registration form captures user info
✅ Lead data saved to Firebase collection

### Browser Console (Success)
```
🔥 Firebase: Attempting to save lead...
🔥 Firebase: Email = user@example.com
🔥 Firebase: GDPR Consent = true
🔥 Firebase: Document keys = [name, email, phone, ...]
✅ Firebase: Lead saved successfully! Doc ID = ABC123xyz
```

## 📊 Monitoring

### Check Proxy Status
```bash
ps aux | grep proxy_server
tail -f /home/user/flutter_app_tra020/proxy.log
```

### Check Backend Status
```bash
curl http://localhost:5061/health
curl http://localhost:5062/api/health
```

### Check Port Usage
```bash
netstat -tulpn | grep -E ":(5060|5061|5062)"
```

## 🔄 Restart Procedure (If Needed)

```bash
# 1. Kill existing servers
lsof -ti:5060 | xargs -r kill -9
lsof -ti:5061 | xargs -r kill -9
lsof -ti:5062 | xargs -r kill -9

# 2. Start backend APIs
cd /home/user/flutter_app_tra020/backend
GEMINI_API_KEY="..." nohup python3 api_server.py > backend.log 2>&1 &

cd /home/user/flutter_app_tra020
nohup python3 mongodb_backend_api.py > mongodb_api.log 2>&1 &

# 3. Start proxy server (LAST)
nohup python3 proxy_server.py > proxy.log 2>&1 &

# 4. Verify all services
sleep 3
curl http://localhost:5060/api/health  # Should return backend health
curl http://localhost:5061/health      # Backend API
curl http://localhost:5062/api/health  # MongoDB API
```

## 📝 Summary

- **Issue**: HTTP 501 errors prevented PDF uploads
- **Cause**: Wrong server running on port 5060
- **Fix**: Started proxy server to handle API requests
- **Result**: PDF uploads, vehicle extraction, CAE calculations, and lead storage all working ✅

**Status**: ✅ FIXED - Proxy server operational, backend connectivity restored
