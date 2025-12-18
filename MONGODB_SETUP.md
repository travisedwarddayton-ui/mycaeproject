# MongoDB Connection Setup Guide

**Database**: CAE Express TRA020/TRA010 Backend
**Type**: Firestore MongoDB API (not native MongoDB)
**Date**: 2025-12-18

---

## Connection Details

### Primary Connection String
```
REDACTED_DB_URI
```

### Connection Parameters Breakdown

| Parameter | Value | Description |
|-----------|-------|-------------|
| **Protocol** | `mongodb://` | MongoDB connection protocol |
| **Username** | `fireuser` | Database user |
| **Password** | `REDACTED_DB_CRED` | Authentication password |
| **Host** | `345e34bc-0607-44e9-9083-6ccebc9ca213.europe-west4.firestore.goog` | Firestore MongoDB API endpoint |
| **Port** | `443` | HTTPS port (not standard MongoDB 27017) |
| **Database** | `cae-express-tra020` | Database name |
| **Load Balanced** | `true` | Use load balancing |
| **TLS** | `true` | Encrypted connection required |
| **Auth Mechanism** | `SCRAM-SHA-256` | Authentication method |
| **Retry Writes** | `false` | ⚠️ **CRITICAL**: Must be false for Firestore |

---

## Important Notes

### ⚠️ Firestore MongoDB API Limitations

This is **NOT** a native MongoDB instance. It's Google Firestore with MongoDB-compatible API. Key differences:

1. **No Retry Writes**: `retryWrites=false` is mandatory
   - Firestore doesn't support MongoDB's retry mechanism
   - Connection will fail if this parameter is omitted or set to true

2. **Port 443**: Uses HTTPS port instead of MongoDB's standard 27017
   - All traffic is TLS-encrypted
   - No option for unencrypted connection

3. **Limited Aggregation**: Some MongoDB aggregation features may not work
   - Stick to basic queries, inserts, updates, deletes
   - Test complex aggregations before production use

4. **Transaction Limitations**: Multi-document transactions may behave differently
   - Test thoroughly if using transactions

---

## Environment Variable Setup

### Option 1: .env File (Recommended)

1. Copy `.env.example` to `.env`:
   ```bash
   cp .env.example .env
   ```

2. The MongoDB connection is already configured in `.env.example`:
   ```bash
   MONGODB_URI=REDACTED_DB_URI
   MONGODB_DB=cae-express-tra020
   ```

3. **Important**: Never commit `.env` to version control!
   - It's already in `.gitignore`
   - Contains sensitive credentials

### Option 2: System Environment Variables

```bash
export MONGODB_URI="REDACTED_DB_URI"
export MONGODB_DB="cae-express-tra020"
```

---

## Database Schema

### Collections

#### 1. `leads` Collection
Stores vehicle inspection data and CAE calculations.

**Document Structure**:
```javascript
{
  "_id": ObjectId("..."),
  "email": "user@example.com",
  "name": "John Doe",
  "auth_method": "google | email",
  "status": "new | processing | contacted | closed",
  "created_at": ISODate("2025-12-18T10:30:00.000Z"),
  "updated_at": ISODate("2025-12-18T10:30:00.000Z"),
  "vehicle_data": {
    // 200+ fields from DGT/ITV PDF (see GRECERT_PROCESSOR_REQUIREMENTS.md)
    "vehiculo": {
      "matricula": "1234ABC",
      "marca": "MERCEDES-BENZ",
      "masa_maxima_autorizada_kg": 26000,
      // ... more fields
    },
    "titular_actual": { /* ... */ },
    "renting_arrendamiento": { /* ... */ },
    "historial_titulares": [ /* ... */ ],
    "estado_administrativo": { /* ... */ },
    "itv": { /* ... */ },
    "kilometraje": { /* ... */ },
    // ... more sections
  },
  "caeCalculation": {
    "eligible": true,
    "eligibility_reasons": ["MMA > 3500 kg", "ITV favorable"],
    "ineligibility_reasons": [],
    "cae_value_eur": 280,
    "carrier_payout_eur": 252,
    "tra020_lifetime": {
      "total_cae_eur": 1680,
      "total_carbon_kg": 150000,
      "years_data": [
        {
          "year": 2025,
          "cae_eur": 280,
          "carbon_kg": 25000
        }
      ]
    }
  }
}
```

### Indexes (Recommended)

```javascript
// Create indexes for performance
db.leads.createIndex({ "email": 1 })
db.leads.createIndex({ "created_at": -1 })
db.leads.createIndex({ "status": 1 })
db.leads.createIndex({ "vehicle_data.vehiculo.matricula": 1 })
db.leads.createIndex({ "vehicle_data.itv.historial_inspecciones.fecha": -1 })
```

---

## Connection Pool Configuration

### Recommended Settings

```python
# Python (PyMongo)
from pymongo import MongoClient

client = MongoClient(
    os.environ['MONGODB_URI'],
    maxPoolSize=50,
    minPoolSize=5,
    serverSelectionTimeoutMS=2000,
    socketTimeoutMS=1000,
    connectTimeoutMS=2000,
    # CRITICAL: Must be False for Firestore
    retryWrites=False
)

db = client[os.environ['MONGODB_DB']]
leads_collection = db['leads']
```

### Connection Pool Parameters

| Parameter | Value | Reason |
|-----------|-------|--------|
| `maxPoolSize` | 50 | Handle concurrent requests |
| `minPoolSize` | 5 | Keep connections warm |
| `serverSelectionTimeoutMS` | 2000 | Fail fast on connection issues |
| `socketTimeoutMS` | 1000 | Prevent hanging queries |
| `connectTimeoutMS` | 2000 | Quick connection establishment |
| `retryWrites` | False | Required for Firestore |

---

## Testing the Connection

### Python Test Script

Create `test_mongodb_connection.py`:

```python
#!/usr/bin/env python3
import os
from pymongo import MongoClient
from datetime import datetime

# Load connection string
MONGODB_URI = "REDACTED_DB_URI"
MONGODB_DB = "cae-express-tra020"

print("🔗 Testing MongoDB (Firestore API) connection...")
print(f"📍 Host: 345e34bc-0607-44e9-9083-6ccebc9ca213.europe-west4.firestore.goog")
print(f"📦 Database: {MONGODB_DB}")

try:
    # Create client
    client = MongoClient(
        MONGODB_URI,
        maxPoolSize=10,
        serverSelectionTimeoutMS=5000,
        retryWrites=False  # CRITICAL for Firestore
    )
    
    # Test connection
    client.admin.command('ping')
    print("✅ Connection successful!")
    
    # Get database
    db = client[MONGODB_DB]
    
    # List collections
    collections = db.list_collection_names()
    print(f"📚 Collections: {collections}")
    
    # Test leads collection
    leads = db['leads']
    count = leads.count_documents({})
    print(f"📊 Total leads: {count}")
    
    # Insert test document
    test_lead = {
        "email": "test@example.com",
        "name": "Test User",
        "status": "test",
        "created_at": datetime.utcnow(),
        "vehicle_data": {
            "vehiculo": {
                "matricula": "TEST123"
            }
        },
        "test": True
    }
    
    result = leads.insert_one(test_lead)
    print(f"✅ Test insert successful: {result.inserted_id}")
    
    # Delete test document
    leads.delete_one({"_id": result.inserted_id})
    print("🗑️ Test document cleaned up")
    
    print("\n✅ All tests passed!")
    print("🎉 MongoDB connection is working correctly!")
    
except Exception as e:
    print(f"❌ Connection failed: {e}")
    import traceback
    traceback.print_exc()
    
finally:
    if 'client' in locals():
        client.close()
        print("🔌 Connection closed")
```

Run the test:
```bash
python3 test_mongodb_connection.py
```

Expected output:
```
🔗 Testing MongoDB (Firestore API) connection...
📍 Host: 345e34bc-0607-44e9-9083-6ccebc9ca213.europe-west4.firestore.goog
📦 Database: cae-express-tra020
✅ Connection successful!
📚 Collections: ['leads']
📊 Total leads: 150
✅ Test insert successful: 507f1f77bcf86cd799439011
🗑️ Test document cleaned up

✅ All tests passed!
🎉 MongoDB connection is working correctly!
🔌 Connection closed
```

---

## Common Connection Issues

### Issue 1: `retryWrites` Error
**Symptom**: Connection fails with "retryWrites not supported"

**Solution**: Ensure `retryWrites=false` in connection string
```python
# WRONG
client = MongoClient(uri, retryWrites=True)  # ❌

# CORRECT
client = MongoClient(uri, retryWrites=False)  # ✅
```

### Issue 2: Authentication Failed
**Symptom**: "Authentication failed" or "Invalid credentials"

**Solution**: Verify password is exact (case-sensitive):
```
REDACTED_DB_CRED
```

### Issue 3: Timeout Errors
**Symptom**: "Server selection timeout" or "Connection timeout"

**Solutions**:
1. Check network connectivity
2. Verify firewall rules allow port 443 outbound
3. Increase timeout values:
   ```python
   client = MongoClient(uri, serverSelectionTimeoutMS=10000)
   ```

### Issue 4: TLS/SSL Errors
**Symptom**: "SSL handshake failed" or "Certificate verification failed"

**Solution**: Ensure TLS is enabled and port is 443:
```
mongodb://...@...firestore.goog:443/...?tls=true
```

---

## Security Best Practices

### 1. Never Hardcode Credentials
❌ **Bad**:
```python
MONGODB_URI = "mongodb://fireuser:REDACTED_DB_CRED@..."
```

✅ **Good**:
```python
MONGODB_URI = os.environ.get('MONGODB_URI')
```

### 2. Rotate Credentials Regularly
- Firestore allows password rotation
- Update all instances when rotating
- Store in secure secret management (e.g., Google Secret Manager)

### 3. Use IP Whitelisting
- Firestore supports IP restrictions
- Restrict to known backend server IPs in production

### 4. Monitor Connection Logs
- Track failed authentication attempts
- Alert on unusual connection patterns

---

## Backend Implementation Example

### Flask Application Setup

```python
# backend/database.py
import os
from pymongo import MongoClient
from pymongo.errors import ConnectionFailure, ServerSelectionTimeoutError

class Database:
    def __init__(self):
        self.client = None
        self.db = None
        self.connect()
    
    def connect(self):
        try:
            uri = os.environ.get('MONGODB_URI')
            db_name = os.environ.get('MONGODB_DB', 'cae-express-tra020')
            
            if not uri:
                raise ValueError("MONGODB_URI environment variable not set")
            
            # Connect with proper configuration
            self.client = MongoClient(
                uri,
                maxPoolSize=50,
                minPoolSize=5,
                serverSelectionTimeoutMS=2000,
                socketTimeoutMS=1000,
                connectTimeoutMS=2000,
                retryWrites=False  # CRITICAL for Firestore
            )
            
            # Test connection
            self.client.admin.command('ping')
            
            self.db = self.client[db_name]
            print(f"✅ Connected to MongoDB: {db_name}")
            
        except Exception as e:
            print(f"❌ MongoDB connection failed: {e}")
            raise
    
    def get_leads_collection(self):
        return self.db['leads']
    
    def close(self):
        if self.client:
            self.client.close()
            print("🔌 MongoDB connection closed")

# Usage
db = Database()
leads = db.get_leads_collection()
```

---

## Monitoring and Health Checks

### Health Check Endpoint

```python
@app.route('/health')
def health_check():
    try:
        # Test MongoDB connection
        db.client.admin.command('ping')
        mongodb_status = "connected"
    except Exception as e:
        mongodb_status = f"disconnected: {str(e)}"
    
    return jsonify({
        "status": "healthy" if mongodb_status == "connected" else "unhealthy",
        "mongodb": mongodb_status,
        "timestamp": datetime.utcnow().isoformat()
    })
```

### Connection Pool Monitoring

```python
def get_pool_stats():
    if hasattr(db.client, 'nodes'):
        # Get pool statistics
        for node in db.client.nodes:
            pool = db.client._topology._servers[node]._pool
            return {
                "active_connections": pool.active_sockets,
                "max_pool_size": pool.opts.max_pool_size,
                "min_pool_size": pool.opts.min_pool_size
            }
    return {}
```

---

## Troubleshooting Checklist

- [ ] Connection string includes `retryWrites=false`
- [ ] Port is 443 (not 27017)
- [ ] TLS is enabled (`tls=true`)
- [ ] Password is exact match (case-sensitive)
- [ ] Firewall allows outbound port 443
- [ ] Environment variable is set correctly
- [ ] Connection pool settings are reasonable
- [ ] Timeouts are configured
- [ ] Error handling is implemented
- [ ] Health checks are in place

---

## Support Resources

- **Firestore MongoDB API Docs**: https://cloud.google.com/firestore/docs/mongodb-api
- **PyMongo Documentation**: https://pymongo.readthedocs.io/
- **Connection String Format**: https://docs.mongodb.com/manual/reference/connection-string/

---

**Last Updated**: 2025-12-18
**Status**: Active Configuration
**Environment**: Production/Development
