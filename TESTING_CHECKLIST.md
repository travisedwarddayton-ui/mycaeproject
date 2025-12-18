# 🧪 TRA020 Grecert Processor - Testing Checklist

## ✅ Quick Start Testing Guide

### **Step 1: Verify System Health**

```bash
# Check backend is running
curl https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/health

# Expected response:
{
  "status": "healthy",
  "services": {
    "mongodb": "connected",
    "gemini": "configured",
    "database_stats": {
      "connection_status": "connected",
      "database": "cae-express-tra020",
      "total_leads": 0
    }
  }
}
```

**✅ Pass Criteria**: All services show "connected" or "configured"

---

### **Step 2: Open Grecert UI**

1. Open in browser:
   ```
   https://8080-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/grecert_processor.html
   ```

2. Verify page loads with:
   - 🚛 Grecert TRA020 Processor header
   - Client NIF/CIF input field (pre-filled with "B12345678, TRANSPORTES SA")
   - Upload area with drag/drop zone
   - Empty results table

**✅ Pass Criteria**: UI loads without errors, all elements visible

---

### **Step 3: Prepare Test Data**

**Option A: Use Sample Client List**
```
B12345678, TRANSPORTES SA, LOGISTICA SL
```

**Option B: Create Custom Client List**
- Enter real client NIF/CIF values
- Comma-separated format
- Mix of NIF and company names accepted

**✅ Pass Criteria**: Client list entered in input field

---

### **Step 4: Upload PDF**

**Prepare a DGT Vehicle Report PDF with**:
- Vehicle registration (Matrícula)
- Owner information (Titular)
- Inspection history (Historial ITVs)
- At least 2 ITV inspections with dates and kilometros

**Upload Methods**:
1. **Drag and drop** PDF onto upload area
2. **Click** upload area to select file

**✅ Pass Criteria**: 
- File appears in file list
- Shows file name and size
- Status badge shows "⏳ Pending"
- "🚀 Process All Files" button becomes enabled

---

### **Step 5: Process Files**

1. Click "🚀 Process All Files"
2. Watch progress:
   - File status changes to "⚙️ Processing"
   - Progress bar fills
   - File status changes to "✅ Success" (or "❌ Error")

**Expected Processing Flow**:
```
⏳ Pending → ⚙️ Processing → ✅ Success
```

**✅ Pass Criteria**: 
- Progress bar completes
- File status shows "✅ Success"
- No errors displayed

---

### **Step 6: Verify Results Table**

**Check Results Display**:
- Table appears below upload section
- Statistics update:
  - **Total**: Count of processed vehicles
  - **Eligible**: Vehicles without comments (eligible for CAE)
  - **Not Eligible**: Vehicles with comments (reasons for ineligibility)

**Verify Table Columns** (11 columns):
1. **Matrícula** - Vehicle registration
2. **Fecha penúlti** - Penultimate inspection date (DD/MM/YYYY)
3. **Lectura k** - Penultimate odometer reading (Spanish format: 125.000)
4. **Fecha últ** - Last inspection date (DD/MM/YYYY)
5. **Lectura k** - Last odometer reading (Spanish format: 145.000)
6. **Días entre** - Days between inspections
7. **km ITVs** - Distance between inspections (Spanish format: 20.000)
8. **km 1 año** - Annual distance (Spanish format: 24.662,16)
9. **km int** - International km from tachograph
10. **km nac** - National km (Spanish format: 24.662,16)
11. **Comentarios** - Comments (empty = eligible, text = reason for ineligibility)

**✅ Pass Criteria**: 
- All columns present
- Numbers use Spanish formatting (. for thousands, , for decimals)
- Dates in DD/MM/YYYY format
- Eligible vehicles shown in green
- Not eligible vehicles shown in red

---

### **Step 7: Validate Business Rules**

#### **BR-001: Client Ownership Validation**
- **Test**: Upload PDF with owner NOT in client list
- **Expected**: Comment = "El vehículo no es susceptible de generar CAEs"
- **✅ Pass**: Non-client vehicles flagged correctly

#### **BR-002: Renting Validation**
- **Test**: Upload PDF with renting < 14 months
- **Expected**: Comment = "El vehículo no es susceptible de generar CAEs"
- **✅ Pass**: Short-term rentals flagged correctly

#### **BR-003: Date Cutoff (01/01/2023)**
- **Test**: Upload PDF with ownership change after 01/01/2023
- **Expected**: Specific comment about ownership transition
- **✅ Pass**: Ownership changes tracked correctly

#### **BR-004: BAJAS Detection**
- **Test**: Upload PDF with vehicle decommissioned after 01/01/2023
- **Expected**: Comment = "Vehículo de baja del [start] hasta el [end]"
- **✅ Pass**: BAJAS detected and dated correctly

#### **BR-005: Filter DESFAVORABLE/NEGATIVO**
- **Test**: Upload PDF with DESFAVORABLE or NEGATIVO inspection
- **Expected**: Those inspections skipped, only FAVORABLE used
- **✅ Pass**: Invalid inspections ignored

#### **BR-006: Filter Decreasing Odometer**
- **Test**: Upload PDF with odometer reading < previous reading
- **Expected**: Decreasing reading skipped
- **✅ Pass**: Odometer rollback detected

#### **BR-007: Calculate km ITVs**
- **Test**: Verify calculation = Last km - Penultimate km
- **Expected**: `km ITVs = Lectura k_2 - Lectura k`
- **✅ Pass**: Distance calculated correctly

#### **BR-008: Calculate km 1 año**
- **Test**: Verify formula = (km ITVs / Days) × 365.25
- **Expected**: Annual distance extrapolated
- **✅ Pass**: Annual distance calculated correctly

#### **BR-009: Calculate km nac**
- **Test**: Verify formula = km 1 año - km int
- **Expected**: National km = Annual km - International km
- **✅ Pass**: National distance calculated correctly

---

### **Step 8: Verify MongoDB Storage**

**Option A: Use API**
```bash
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
      "vehicle_data": { ... },
      "caeCalculation": {
        "tra020_result": { ... }
      },
      "created_at": "2024-03-20T10:30:00Z"
    }
  ],
  "metadata": {
    "total_count": 1,
    "fetch_time": 0.234
  }
}
```

**Option B: Use Python**
```python
from pymongo import MongoClient

client = MongoClient("REDACTED_DB_URI")
db = client["cae-express-tra020"]
leads = db["leads"]

print(f"Total leads: {leads.count_documents({})}")
```

**✅ Pass Criteria**: 
- Leads saved to MongoDB
- All fields present (email, vehicle_data, caeCalculation, timestamps)
- TRA020 result included in caeCalculation

---

### **Step 9: Test Error Handling**

#### **Test 1: Invalid PDF**
- **Action**: Upload non-PDF file
- **Expected**: Alert "Please select PDF files only"
- **✅ Pass**: Invalid files rejected

#### **Test 2: Empty Client List**
- **Action**: Clear client list, try to process
- **Expected**: Alert "Please enter at least one client identifier"
- **✅ Pass**: Validation enforced

#### **Test 3: Corrupted PDF**
- **Action**: Upload corrupted/unreadable PDF
- **Expected**: File status shows "❌ Error" with message
- **✅ Pass**: Errors handled gracefully

#### **Test 4: Backend Down**
- **Action**: Stop backend, try to upload
- **Expected**: File status shows "❌ Error" with "Failed to fetch"
- **✅ Pass**: Network errors caught

---

### **Step 10: Performance Testing**

**Test Batch Processing**:
1. Upload 10 PDFs simultaneously
2. Click "🚀 Process All Files"
3. Measure total processing time

**Expected Performance**:
- **Single PDF**: < 5 seconds
- **10 PDFs**: < 60 seconds
- **Progress bar**: Updates smoothly
- **No timeouts**: All files complete

**✅ Pass Criteria**: 
- All files process successfully
- No timeouts or hangs
- Progress bar reaches 100%
- Results table shows all vehicles

---

## 📊 Test Results Summary

### **System Components**
- [ ] Backend Health Check
- [ ] MongoDB Connection
- [ ] Gemini API Configuration
- [ ] TRA020 Processor Initialization

### **Frontend UI**
- [ ] Page loads correctly
- [ ] Upload area functional
- [ ] Client list configuration works
- [ ] File list displays correctly
- [ ] Progress bar updates
- [ ] Results table renders

### **API Endpoints**
- [ ] `/health` returns 200
- [ ] `/api/extract-pdf` extracts data
- [ ] `/api/tra020/process` calculates correctly
- [ ] `/api/save-lead` saves to MongoDB
- [ ] `/api/processor/all-leads` retrieves data

### **Business Rules (TRA020)**
- [ ] BR-001: Client ownership validation
- [ ] BR-002: Renting status validation
- [ ] BR-003: Date cutoff (01/01/2023)
- [ ] BR-004: BAJAS detection
- [ ] BR-005: Filter DESFAVORABLE/NEGATIVO
- [ ] BR-006: Filter decreasing odometer
- [ ] BR-007: Calculate km ITVs
- [ ] BR-008: Calculate km 1 año
- [ ] BR-009: Calculate km nac

### **Data Validation**
- [ ] Spanish number formatting (1.234,56)
- [ ] Date format (DD/MM/YYYY)
- [ ] Comments in Spanish
- [ ] Eligible/Not eligible color coding
- [ ] Statistics update correctly

### **Error Handling**
- [ ] Invalid files rejected
- [ ] Empty client list validation
- [ ] Corrupted PDF handling
- [ ] Network errors caught
- [ ] Error messages displayed

### **Performance**
- [ ] Single PDF < 5 seconds
- [ ] Batch processing works
- [ ] No timeouts
- [ ] Progress tracking accurate

---

## 🎯 Acceptance Criteria

### **Functionality** (Must Pass All)
✅ **PDF Upload**: Drag/drop or file picker works  
✅ **Gemini Extraction**: Returns 200+ fields  
✅ **TRA020 Processing**: All 9 rules applied correctly  
✅ **MongoDB Storage**: Data persisted with timestamps  
✅ **Results Display**: 11-column table with Spanish formatting  

### **Performance** (Target Metrics)
✅ **Single Vehicle**: < 5 seconds end-to-end  
✅ **10 Vehicles**: < 60 seconds total  
✅ **Extraction Accuracy**: > 95% fields extracted correctly  
✅ **Calculation Accuracy**: 100% match with manual calculations  

### **User Experience** (Quality Metrics)
✅ **UI Responsiveness**: No lag or freezing  
✅ **Error Messages**: Clear and actionable  
✅ **Progress Feedback**: Real-time status updates  
✅ **Results Clarity**: Easy to understand eligible vs not eligible  

### **Data Quality** (Validation)
✅ **Spanish Formatting**: Correct thousands separator (.) and decimal (,)  
✅ **Date Format**: DD/MM/YYYY consistently  
✅ **Comments**: Spanish language, grammatically correct  
✅ **Calculations**: Match manual verification (±0.01)  

---

## 🚨 Known Issues / Limitations

### **Current Limitations**
1. **PDF Quality**: Gemini extraction accuracy depends on PDF quality (scanned vs native)
2. **Firestore Writes**: Cannot use `retryWrites=true` (Firestore limitation)
3. **File Size**: Large PDFs (>10MB) may take longer to process
4. **Concurrent Uploads**: Frontend processes sequentially, not in parallel

### **Future Enhancements**
- [ ] Add authentication/authorization
- [ ] Implement parallel PDF processing
- [ ] Add PDF preview before processing
- [ ] Export results to Excel
- [ ] Email notifications on completion
- [ ] Admin dashboard for bulk operations

---

## 📞 Troubleshooting

### **Problem: Backend Health Check Fails**
**Solution**:
```bash
# Check if backend is running
curl https://5061-irb7spfrxfrcjueit418h-583b4d74.sandbox.novita.ai/health

# If down, check logs or restart
```

### **Problem: Gemini Extraction Returns Empty Data**
**Solution**:
- Verify Gemini API key is correct
- Check PDF is not corrupted or encrypted
- Try with a different PDF

### **Problem: MongoDB Connection Error**
**Solution**:
- Verify connection string in `.env`
- Check `retryWrites=false` is set
- Test connection with Python script

### **Problem: TRA020 Calculations Incorrect**
**Solution**:
- Verify input data (dates, kilometros)
- Check client list matches vehicle owner
- Review business rules logic

### **Problem: Frontend Shows 404 Error**
**Solution**:
- Verify frontend server is running on port 8080
- Check `grecert_processor.html` exists
- Clear browser cache

---

## ✅ Final Verification

**Pre-Production Checklist**:
- [ ] All 9 TRA020 business rules tested
- [ ] MongoDB connection stable
- [ ] Gemini API rate limits understood
- [ ] Error handling covers all cases
- [ ] Performance meets targets
- [ ] Documentation up-to-date
- [ ] Sample PDFs tested successfully
- [ ] User acceptance testing completed

**Production Readiness Score**: ___/10

**Tester Name**: ________________  
**Date**: ________________  
**Notes**: ________________

---

**Status**: 🟢 READY FOR TESTING  
**Last Updated**: 2024-12-18  
**Version**: 1.0.0-phase2
