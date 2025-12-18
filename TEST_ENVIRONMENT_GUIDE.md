# 🧪 TRA020 Grecert Processor - Test Environment Guide

## ✅ LIVE TEST ENVIRONMENT - Ready for Testing

**Status**: 🟢 **FULLY OPERATIONAL**  
**Date**: December 18, 2024  
**Environment**: Production Sandbox

---

## 🌐 Test Environment URLs

### **Primary Application**
```
🖥️ Grecert UI (Main Interface):
https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html

⚙️ Backend API:
https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai

💚 Health Check:
https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/health
```

### **Testing Tools**
```
🧪 TRA020 Test Interface (Technical Testing):
https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/test_tra020.html
```

---

## 🚀 Quick Start - Test in 5 Minutes

### **Step 1: Open Grecert UI** (30 seconds)
Click this link: https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html

You should see:
- ✅ Blue header: "🚛 Grecert TRA020 Processor"
- ✅ Client NIF/CIF input field (pre-filled)
- ✅ Upload area with drag/drop zone
- ✅ Empty results table

### **Step 2: Configure Client List** (30 seconds)
The client list is already pre-filled with sample data:
```
B12345678, TRANSPORTES SA
```

**What this means**: Vehicles owned by these clients will be considered eligible.

You can modify this list to match your real clients (comma-separated).

### **Step 3: Get a Test PDF** (1 minute)

**Option A: Use Your Own PDF**
- Upload any DGT vehicle report PDF you have
- Should contain: Matrícula, Titular info, ITV history

**Option B: Test Without PDF (API Testing)**
- Skip to "Testing Without PDF" section below
- Use the API directly with sample data

### **Step 4: Upload and Process** (2 minutes)

1. **Drag and Drop** your PDF onto the upload area
   - OR click the upload area to select file

2. **Verify File Appears**:
   - File name shown
   - File size displayed
   - Status: "⏳ Pending"
   - "🚀 Process All Files" button enabled

3. **Click "🚀 Process All Files"**

4. **Watch Processing**:
   - Status changes to "⚙️ Processing"
   - Progress bar fills
   - Status changes to "✅ Success"

### **Step 5: Review Results** (1 minute)

Check the results table for:
- ✅ **11 columns** displayed
- ✅ **Spanish number format**: 1.234,56 (not 1,234.56)
- ✅ **Dates**: DD/MM/YYYY format
- ✅ **Statistics**: Total / Eligible / Not Eligible counts
- ✅ **Color coding**: Green = eligible, Red = not eligible
- ✅ **Comments**: Hover to see full text

---

## 📊 Understanding the Results

### **TRA020 Output Table (11 Columns)**

| Column | Description | Example |
|--------|-------------|---------|
| **Matrícula** | Vehicle registration | 1234ABC |
| **Fecha penúlti** | Penultimate ITV date | 15/03/2024 |
| **Lectura k** | Penultimate odometer | 125.000 |
| **Fecha últ** | Last ITV date | 20/09/2024 |
| **Lectura k** | Last odometer | 145.000 |
| **Días entre** | Days between ITVs | 189 |
| **km ITVs** | Distance traveled | 20.000 |
| **km 1 año** | Annual distance | 24.662,16 |
| **km int** | International km | 0 |
| **km nac** | National km | 24.662,16 |
| **Comentarios** | Eligibility comments | (empty or reason) |

### **Interpreting Results**

✅ **ELIGIBLE** (Empty Comentarios):
```
Matrícula: 1234ABC
km 1 año: 24.662,16
km nac: 24.662,16
Comentarios: -

✅ This vehicle IS eligible for CAE
```

❌ **NOT ELIGIBLE** (Has Comentarios):
```
Matrícula: 9999XYZ
Comentarios: El vehículo no es susceptible de generar CAEs

❌ This vehicle is NOT eligible for CAE
Reason: Owner not in client list
```

### **Common Comments (Spanish)**

| Comment | Meaning | Rule |
|---------|---------|------|
| `El vehículo no es susceptible de generar CAEs` | Not eligible (ownership issue) | BR-001 |
| `Vehículo de baja del [date] hasta el [date]` | Vehicle decommissioned | BR-004 |
| `Renting inferior a 14 meses` | Rental period < 14 months | BR-002 |
| `Cambio de titularidad después del 01/01/2023` | Ownership changed after cutoff | BR-003 |

---

## 🧪 Testing Scenarios

### **Test Scenario 1: Eligible Vehicle**
**Goal**: Verify system correctly identifies eligible vehicles

**Expected Client Owner**: B12345678 or TRANSPORTES SA

**What to Check**:
- ✅ Vehicle owner matches client list
- ✅ At least 2 FAVORABLE ITV inspections
- ✅ No decreasing odometer readings
- ✅ Distance calculations correct
- ✅ **Comentarios is empty** (eligible)
- ✅ **km nac** shown in green

**Expected Output**:
```
Matrícula: [your vehicle]
Fecha penúlti: [date]
Lectura k: [number with Spanish format]
Fecha últ: [date]
Lectura k_2: [number with Spanish format]
Días entre: [days]
km ITVs: [calculated distance]
km 1 año: [annual distance with 2 decimals]
km int: 0
km nac: [same as km 1 año]
Comentarios: -
```

---

### **Test Scenario 2: Non-Eligible Vehicle (Wrong Owner)**
**Goal**: Verify BR-001 (client ownership validation)

**Expected Owner**: NOT in client list

**What to Check**:
- ❌ Vehicle owner does NOT match client list
- ❌ **Comentarios**: "El vehículo no es susceptible de generar CAEs"
- ❌ **km nac** shown in red

**Expected Output**:
```
Matrícula: [your vehicle]
Comentarios: El vehículo no es susceptible de generar CAEs
```

---

### **Test Scenario 3: Rental Vehicle (14-Month Rule)**
**Goal**: Verify BR-002 (14-month rental validation)

**Expected**: Vehicle with renting period ≥ 14 months

**What to Check**:
- ✅ Renting status detected
- ✅ Rental period ≥ 14 months → ELIGIBLE
- ❌ Rental period < 14 months → NOT ELIGIBLE

**Expected Output (Eligible)**:
```
Matrícula: [your vehicle]
Comentarios: -
Status: ✅ ELIGIBLE (14-month rental validated)
```

---

### **Test Scenario 4: Decommissioned Vehicle (BAJAS)**
**Goal**: Verify BR-004 (BAJAS detection)

**Expected**: Vehicle with BAJA after 01/01/2023

**What to Check**:
- ❌ **Comentarios**: "Vehículo de baja del [start] hasta el [end]"

**Expected Output**:
```
Matrícula: [your vehicle]
Comentarios: Vehículo de baja del 15/03/2024 hasta el 20/09/2024
```

---

### **Test Scenario 5: Invalid ITV Results**
**Goal**: Verify BR-005 (filter DESFAVORABLE/NEGATIVO)

**Expected**: Vehicle with DESFAVORABLE or NEGATIVO inspections

**What to Check**:
- ✅ System skips invalid inspections
- ✅ Only uses FAVORABLE inspections for calculations
- ✅ Distance calculated from valid inspections only

---

### **Test Scenario 6: Decreasing Odometer**
**Goal**: Verify BR-006 (filter decreasing readings)

**Expected**: Vehicle with odometer reading < previous reading

**What to Check**:
- ✅ System skips decreasing readings
- ✅ Only uses increasing readings for calculations
- ✅ No negative distances in km ITVs

---

## 🔌 Testing Without PDF (API Testing)

If you don't have a PDF ready, test directly via API:

### **Method 1: Test TRA020 Processing Only**

```bash
# Test with sample vehicle data
curl -X POST https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/api/tra020/process \
  -H "Content-Type: application/json" \
  -d '{
    "vehicle_data": {
      "matricula": "1234ABC",
      "titular": {
        "nombre": "TRANSPORTES SA",
        "nif": "B12345678"
      },
      "historial_inspecciones": [
        {
          "fecha": "15/03/2024",
          "resultado": "FAVORABLE",
          "kilometros": 125000
        },
        {
          "fecha": "20/09/2024",
          "resultado": "FAVORABLE",
          "kilometros": 145000
        }
      ]
    },
    "client_list": ["B12345678", "TRANSPORTES SA"],
    "km_int": 0
  }'
```

**Expected Response**:
```json
{
  "success": true,
  "result": {
    "Matrícula": "1234ABC",
    "Fecha penúlti": "15/03/2024",
    "Lectura k": 125000,
    "Fecha últ": "20/09/2024",
    "Lectura k_2": 145000,
    "Días entre": 189,
    "km ITVs": 20000,
    "km 1 año": 24662.16,
    "km int": 0,
    "km nac": 24662.16,
    "Comentarios": ""
  }
}
```

### **Method 2: Use Testing Interface**

1. Open: https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/test_tra020.html

2. Click "🚀 Process Vehicle" to test with pre-loaded sample data

3. View JSON response and formatted results

---

## 📊 Verifying Calculations

### **Manual Verification Formula**

```
km ITVs = Last odometer - Penultimate odometer
       = 145,000 - 125,000
       = 20,000 km

Días entre = Days between ITVs
          = 20/09/2024 - 15/03/2024
          = 189 days

km 1 año = (km ITVs / Días entre) × 365.25
        = (20,000 / 189) × 365.25
        = 105.82 × 365.25
        = 24,662.16 km/año

km nac = km 1 año - km int
      = 24,662.16 - 0
      = 24,662.16 km
```

### **Expected Accuracy**
- ✅ Calculations match manual verification (±0.01)
- ✅ Spanish formatting: `24.662,16` (not `24,662.16`)
- ✅ Dates: `20/09/2024` (not `09/20/2024`)

---

## 🗄️ Verifying Database Storage

### **Option 1: Use API Endpoint**

```bash
# Get all leads (Grecert admin view)
curl https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/api/processor/all-leads
```

**Expected Response**:
```json
{
  "success": true,
  "leads": [
    {
      "_id": "67abc123...",
      "email": "grecert@processor.com",
      "vehicle_data": {
        "matricula": "1234ABC",
        ...
      },
      "caeCalculation": {
        "tra020_result": {
          "Matrícula": "1234ABC",
          "km 1 año": 24662.16,
          ...
        }
      },
      "created_at": "2024-12-18T10:30:00Z"
    }
  ],
  "metadata": {
    "total_count": 1,
    "fetch_time": 0.234
  }
}
```

### **Option 2: Direct MongoDB Query**

```python
from pymongo import MongoClient

# Connect to MongoDB
client = MongoClient("REDACTED_DB_URI")

db = client["cae-express-tra020"]
leads = db["leads"]

# Count total leads
total = leads.count_documents({})
print(f"Total leads: {total}")

# Get recent leads
for lead in leads.find().sort("created_at", -1).limit(5):
    print(f"Lead: {lead['vehicle_data']['matricula']}")
    print(f"Created: {lead['created_at']}")
    print(f"Eligible: {'Yes' if not lead['caeCalculation']['tra020_result']['Comentarios'] else 'No'}")
    print("---")
```

---

## ✅ Test Checklist

### **Before Testing**
- [ ] Frontend UI loads (https://8080-.../grecert_processor.html)
- [ ] Backend health check passes (https://5061-.../health)
- [ ] MongoDB connected
- [ ] Gemini API configured

### **During Testing**
- [ ] Can upload PDF (drag/drop or file picker)
- [ ] Client list configuration works
- [ ] Progress bar updates correctly
- [ ] File status changes: Pending → Processing → Success
- [ ] Results table appears

### **After Testing**
- [ ] Results table has 11 columns
- [ ] Spanish formatting applied (1.234,56)
- [ ] Dates in DD/MM/YYYY format
- [ ] Statistics updated (Total/Eligible/Not Eligible)
- [ ] Comments in Spanish
- [ ] Colors correct (green/red)

### **Data Validation**
- [ ] Calculations match manual verification
- [ ] Eligible vehicles have empty Comentarios
- [ ] Not eligible vehicles have Spanish comments
- [ ] MongoDB saved data correctly
- [ ] All 9 business rules applied

---

## 🚨 Troubleshooting

### **Problem: Frontend doesn't load**
```bash
# Check if server is running
curl -I https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html

# Should return: HTTP/1.1 200 OK
```

### **Problem: Backend not responding**
```bash
# Check backend health
curl https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/health

# Should return: {"status": "healthy", ...}
```

### **Problem: PDF upload fails**
- ✅ Check PDF is not corrupted
- ✅ Check PDF size < 10MB
- ✅ Verify PDF is DGT vehicle report format
- ✅ Check browser console for errors

### **Problem: Gemini extraction returns empty data**
- ✅ Verify PDF is not encrypted
- ✅ Check PDF quality (scanned vs native)
- ✅ Try with different PDF
- ✅ Check Gemini API key in backend logs

### **Problem: MongoDB connection error**
```bash
# Test MongoDB connection
python3 -c "
from pymongo import MongoClient
client = MongoClient('REDACTED_DB_URI')
db = client['cae-express-tra020']
print(f'Connected: {db.list_collection_names()}')
"
```

### **Problem: Calculations incorrect**
- ✅ Verify input dates are correct
- ✅ Check odometer readings are not decreasing
- ✅ Verify only FAVORABLE inspections used
- ✅ Manual calculation to verify formula

---

## 📞 Support & Resources

### **Documentation**
- `GRECERT_WORKFLOW.md` - Complete workflow guide
- `TRA020_COMPLETE.md` - Technical documentation
- `TESTING_CHECKLIST.md` - Detailed testing procedures
- `DEPLOYMENT_SUMMARY.md` - Deployment information

### **Live Monitoring**
- **Backend Health**: https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/health
- **API Docs**: See `GRECERT_WORKFLOW.md` for endpoint reference

### **GitHub**
- **Repository**: https://github.com/travisedwarddayton-ui/mycaeproject
- **Pull Request**: https://github.com/travisedwarddayton-ui/mycaeproject/pull/1
- **Branch**: `genspark_ai_developer`

---

## 🎯 Test Environment Status

| Component | Status | URL |
|-----------|--------|-----|
| Frontend UI | 🟢 Online | https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html |
| Backend API | 🟢 Online | https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai |
| MongoDB | 🟢 Connected | cae-express-tra020 |
| Gemini API | 🟢 Configured | gemini-2.5-pro |
| TRA020 Processor | 🟢 Operational | 9/9 rules |

---

## 🎉 Ready to Test!

**Your test environment is fully operational and ready for testing.**

👉 **Start here**: https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html

If you encounter any issues or have questions, all documentation is available in the repository.

**Happy Testing! 🚀**
