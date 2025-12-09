# 🚀 GCP Memorystore Redis Setup Guide

## Production-Scale Session Storage for CAE Express

---

## 📋 **STEP 1: Create Redis Instance in GCP**

### Navigate to GCP Console
1. Go to: https://console.cloud.google.com/
2. Select project: `cae-express-tra020`
3. Search for "Memorystore" in top search bar
4. Click **"Memorystore for Redis"**
5. Click **"ENABLE API"** (if not already enabled)

### Create Redis Instance
Click **"CREATE INSTANCE"** and configure:

| Setting | Value | Notes |
|---------|-------|-------|
| **Instance ID** | `cae-auth-sessions` | Unique identifier |
| **Display name** | `CAE Authentication Sessions` | Friendly name |
| **Tier** | **Standard** | ✅ High availability + automatic failover |
| **Capacity** | **1 GB** | Handles ~100K sessions |
| **Region** | **europe-west4** (Netherlands) | Match your Firestore region |
| **Zone** | Any (automatic) | Auto-selected for redundancy |
| **Redis version** | **7.0** | Latest stable version |
| **Network** | **default** | Use default VPC |

**Estimated Cost:** ~$50-70/month for 1GB Standard tier

Click **"CREATE"** - Provisioning takes 5-10 minutes ⏱️

---

## 📋 **STEP 2: Get Connection Details**

### Once provisioned (status: READY)
1. Click on instance name: `cae-auth-sessions`
2. Find **"Primary Endpoint"** section
3. Copy these values:

```
Primary Endpoint: 10.x.x.x:6379
   └─ Redis Host: 10.x.x.x
   └─ Redis Port: 6379
```

### Check for AUTH
- Look for **"Auth String"** or **"AUTH enabled"**
- If present, copy the password
- If not, AUTH is disabled (no password needed)

---

## 📋 **STEP 3: Configure Backend**

### Run the Setup Script
```bash
cd /home/user/flutter_app_tra020/backend
./setup_redis.sh
```

### The script will ask for:
1. **Redis Host IP** (example: `10.123.45.67`)
2. **Redis Port** (default: `6379`)
3. **Redis Password** (if AUTH enabled)

### Automatic Actions:
✅ Installs Redis Python package  
✅ Creates `.env` file with credentials  
✅ Tests Redis connection  
✅ Validates configuration  

---

## 📋 **STEP 4: Verify Connection**

### Successful Connection
```
✅ Redis connection successful!
   Host: 10.123.45.67:6379
   Status: Connected

✅ SETUP COMPLETE!
```

### Connection Failed
If you see errors, check:
1. **Wait longer** - Instance might still be provisioning
2. **Network rules** - Check VPC firewall rules
3. **Credentials** - Verify host/port/password
4. **Region** - Ensure backend can reach Redis region

---

## 📋 **STEP 5: Restart Backend with Redis**

```bash
cd /home/user/flutter_app_tra020/backend

# Load environment variables
export REDIS_HOST=10.x.x.x
export REDIS_PORT=6379
export REDIS_PASSWORD=your_password  # if AUTH enabled

# Start backend
python3 api_server.py
```

### You should see:
```
✅ Redis connected: 10.x.x.x:6379
🚀 Flask server starting on http://0.0.0.0:5061
```

### If Redis fails:
```
⚠️  Redis connection failed: [error details]
   Falling back to in-memory session storage
```
(Backend still works, but sessions won't persist)

---

## 🔧 **Environment Variables**

### Method 1: .env File (Created by setup script)
```bash
# backend/.env
REDIS_HOST=10.x.x.x
REDIS_PORT=6379
REDIS_PASSWORD=your_password
REDIS_DB=0
```

### Method 2: Export Manually
```bash
export REDIS_HOST=10.x.x.x
export REDIS_PORT=6379
export REDIS_PASSWORD=your_password
```

### Method 3: GCP Cloud Run / App Engine
Set in environment configuration:
- `REDIS_HOST` → Your Redis IP
- `REDIS_PORT` → `6379`
- `REDIS_PASSWORD` → Your password (if enabled)

---

## 📊 **How It Works**

### Session Creation Flow
```
User signs in with Google
  ↓
Backend receives auth data
  ↓
create_server_session(email, name, uid)
  ↓
Generates secure token: "abc123xyz..."
  ↓
Stores in Redis:
  KEY: "session:abc123xyz..."
  VALUE: {"email": "user@email.com", "name": "User", ...}
  EXPIRY: 7 days
  ↓
Returns token to client
  ↓
Client saves token to localStorage
```

### Session Retrieval Flow
```
Client page reload
  ↓
Reads token from localStorage
  ↓
Sends: GET /api/auth/session
  Header: Authorization: Bearer abc123xyz...
  ↓
Backend calls: get_server_session(token)
  ↓
Queries Redis: GET session:abc123xyz...
  ↓
Returns: {email, name, uid}
  ↓
Client navigates to Dashboard with email
```

---

## 🎯 **Benefits of Redis Setup**

| Feature | Benefit |
|---------|---------|
| **Scalability** | Handles thousands of concurrent users |
| **Persistence** | Sessions survive server restarts |
| **Speed** | In-memory, sub-millisecond response |
| **Reliability** | Google-managed, 99.9% uptime SLA |
| **Auto-expiration** | Sessions auto-delete after 7 days |
| **High Availability** | Automatic failover (Standard tier) |
| **Security** | Isolated in GCP VPC, optional AUTH |

---

## 🐛 **Troubleshooting**

### "Connection refused"
- **Cause:** Redis not fully provisioned
- **Fix:** Wait 10 minutes, check GCP Console status

### "Network unreachable"
- **Cause:** Backend can't reach Redis IP
- **Fix:** Check VPC network configuration, ensure same network

### "Authentication failed"
- **Cause:** Wrong password or AUTH not enabled
- **Fix:** Verify AUTH setting in GCP Console

### "Backend still uses in-memory"
- **Cause:** Redis env vars not loaded
- **Fix:** Run `export REDIS_HOST=...` before starting backend

### "Sessions not persisting"
- **Cause:** Client not sending token correctly
- **Fix:** Check Authorization header in API requests

---

## 📈 **Monitoring & Maintenance**

### Check Redis Status
```bash
# In GCP Console
Memorystore → Redis → cae-auth-sessions
```

### View Metrics:
- **CPU Usage** - Should be <50%
- **Memory Usage** - Monitor for capacity
- **Connections** - Track concurrent users
- **Operations/sec** - Session read/write rate

### Auto-Scaling
- Standard tier: Google handles automatically
- Increase capacity if memory >80%

---

## 💰 **Cost Estimation**

### 1 GB Standard Tier
- **Base cost:** ~$50-70/month
- **Capacity:** ~100,000 sessions
- **Redundancy:** Automatic failover included

### 5 GB Standard Tier (for growth)
- **Base cost:** ~$250-300/month
- **Capacity:** ~500,000 sessions

### Cost Optimization
- Start with 1 GB
- Monitor memory usage
- Scale up only when needed
- Sessions auto-expire (7 days)

---

## ✅ **Setup Checklist**

- [ ] GCP Memorystore Redis instance created
- [ ] Instance status: READY
- [ ] Primary endpoint copied
- [ ] `setup_redis.sh` executed successfully
- [ ] Connection test passed
- [ ] `.env` file created with credentials
- [ ] Backend restarted with Redis enabled
- [ ] Confirmed "✅ Redis connected" in logs

---

## 📞 **Next Steps**

After Redis is configured:
1. Test authentication flow on mobile
2. Verify sessions persist across page reloads
3. Monitor Redis metrics in GCP Console
4. Scale capacity as user base grows

---

## 🎉 **You're Done!**

Your backend now uses **production-grade Redis session storage**:
- ✅ Scales to thousands of users
- ✅ Fast, persistent, reliable
- ✅ Managed by Google Cloud

**Questions?** Check troubleshooting section above.
