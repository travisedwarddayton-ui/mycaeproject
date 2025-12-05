# 🔍 DEBUG: TRA020 Fields Not Populating

## 🐛 Issue Description
**Problem:** Primary TRA020 table fields remain empty when uploading PDFs:
- Fecha penúltima
- km penúltima  
- Fecha última
- km última
- Días entre
- km ITV
- km 1 año
- km int

**Backend Status:** ✅ API extracting correctly (verified with curl)  
**Flutter UI:** ❌ Fields not rendering in table

---

## 🔬 Debug Logging Added

### **What Was Added:**
Detailed console logging in `itv_processor_service.dart` to track:
1. Total inspection count
2. Sorted inspection count
3. Each inspection being evaluated:
   - Fecha (date)
   - Kilometros (km)
   - Resultado (result)
4. Skip reasons:
   - DESFAVORABLE/NEGATIVA
   - Km rollback detection
5. Final valid inspection count
6. Whether TRA020 calculations proceed

### **Where to See Logs:**
Open browser **Developer Console** (F12) when uploading PDF to see debug output like:
```
🔍 DEBUG: Total inspections: 3
🔍 DEBUG: Sorted inspections: 3
🔍 DEBUG: Checking inspection - Fecha: 09/02/2023, km: ..., resultado: "FAVORABLE"
   ✅ Added to valid inspections
🔍 DEBUG: Checking inspection - Fecha: 22/02/2024, km: 22290, resultado: "FAVORABLE"
   ✅ Added to valid inspections
🔍 DEBUG: Checking inspection - Fecha: 03/03/2025, km: 45607, resultado: "FAVORABLE CON"
   ✅ Added to valid inspections
🔍 DEBUG: Valid inspections found: 3
✅ DEBUG: Using last 2 valid inspections for TRA020
```

---

## 🧪 Testing Instructions

### **Step 1: Access the App**
**URL:** https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai

### **Step 2: Open Browser Console**
- Press **F12** (or Right-click → Inspect)
- Go to **Console** tab
- Clear any existing logs

### **Step 3: Upload Test PDF**
- Upload `8869MDV.pdf`
- Watch console for debug logs

### **Step 4: Analyze Console Output**

#### **Expected Logs for 8869MDV.pdf:**
```
🔍 DEBUG: Total inspections: 3
🔍 DEBUG: Sorted inspections: 3
🔍 DEBUG: Checking inspection - Fecha: 09/02/2023, km: ???, resultado: "FAVORABLE"
   ✅ Added to valid inspections
🔍 DEBUG: Checking inspection - Fecha: 22/02/2024, km: 22290, resultado: "FAVORABLE"
   ✅ Added to valid inspections  
🔍 DEBUG: Checking inspection - Fecha: 03/03/2025, km: 45607, resultado: "FAVORABLE CON"
   ✅ Added to valid inspections
🔍 DEBUG: Valid inspections found: 3
✅ DEBUG: Using last 2 valid inspections for TRA020
```

#### **What to Look For:**

**✅ Good Signs:**
- `Valid inspections found: 2` or more
- `✅ Using last 2 valid inspections for TRA020`
- No skip messages for the last 2 inspections

**❌ Bad Signs:**
- `Valid inspections found: 0` or `1`
- `❌ Skipped: resultado is DESFAVORABLE`
- `❌ Skipped: km rollback (X < Y)`
- `❌ DEBUG: Not enough valid inspections`

---

## 🔍 Common Issues to Check

### **Issue 1: Not Enough Valid Inspections**
**Log:** `Valid inspections found: 1` (or 0)  
**Cause:** Inspections being skipped due to:
- DESFAVORABLE/NEGATIVA resultado
- Km rollback (decreasing km values)

**Solution:** Check skip reasons in logs

### **Issue 2: Km Rollback Detection**
**Log:** `❌ Skipped: km rollback (45607 < 22290)`  
**Cause:** Inspections sorted wrong or km comparison inverted

**Solution:** Verify sorting is oldest-to-newest

### **Issue 3: Resultado Mismatch**
**Log:** `❌ Skipped: resultado is "FAVORABLE CON DEFECTOS"`  
**Cause:** Backend returning different resultado format than expected

**Solution:** Check actual resultado values from backend

### **Issue 4: Data Not Reaching UI**
**Log:** `✅ Using last 2 valid inspections for TRA020` but UI still empty  
**Cause:** ITVRecord object not being created correctly

**Solution:** Check `_buildRecord` is being called with correct parameters

---

## 🔬 Backend Verification

### **Test Backend Extraction:**
```bash
curl -X POST "http://localhost:5060/api/extract-pdf" \
  -F "pdf=@8869MDV.pdf" | python3 -m json.tool
```

**Expected Output:**
```json
{
  "success": true,
  "data": {
    "matricula": "8869MDV",
    "inspecciones_tecnicas": [
      {"fecha_itv": "03/03/2025", "kilometros": 45607, "resultado": "FAVORABLE CON"},
      {"fecha_itv": "22/02/2024", "kilometros": 22290, "resultado": "FAVORABLE"},
      {"fecha_itv": "09/02/2023", "kilometros": ???, "resultado": "FAVORABLE"}
    ]
  }
}
```

**Verify:**
- ✅ 3 inspections returned
- ✅ Sorted newest-to-oldest (descending)
- ✅ Resultado values are strings
- ✅ Km values are integers

---

## 📊 Expected vs Actual

### **For 8869MDV.pdf:**

**Backend Extraction (Verified ✅):**
```
Matricula: 8869MDV
Inspections: 3
  1. 03/03/2025 - 45,607 km - FAVORABLE CON
  2. 22/02/2024 - 22,290 km - FAVORABLE
  3. 09/02/2023 - ??? km - FAVORABLE
```

**Flutter Processing (Should Calculate):**
```
Sorted chronologically: [2023, 2024, 2025]
Valid inspections: 3 (all FAVORABLE)
Last two:
  - Penúltima: 22/02/2024, 22,290 km
  - Última: 03/03/2025, 45,607 km
Calculations:
  - Días entre: 375 días
  - km ITV: 23,317 km
  - km 1 año: 22,695 km/año
```

**UI Display (Expected):**
```
Matrícula: 8869MDV
Fecha penúltima: 22/02/2024
km penúltima: 22,290
Fecha última: 03/03/2025
km última: 45,607
Días entre: 375
km ITV: 23,317
km 1 año: 22,695
```

---

## 🎯 Debugging Checklist

When TRA020 fields are empty, check in order:

1. **✅ Backend API:**
   - [ ] Inspections returned (count > 0)
   - [ ] Resultado values correct (FAVORABLE, FAVORABLE CON, etc.)
   - [ ] Km values present and numeric
   - [ ] Dates properly formatted

2. **✅ Flutter Console Logs:**
   - [ ] "Total inspections" shows correct count
   - [ ] "Sorted inspections" shows correct count
   - [ ] All inspections logged with correct data
   - [ ] "Valid inspections found" >= 2
   - [ ] "Using last 2 valid inspections" message appears

3. **✅ Skip Analysis:**
   - [ ] No inspections skipped for wrong resultado
   - [ ] No inspections skipped for km rollback
   - [ ] If skips occur, understand why

4. **✅ UI Data:**
   - [ ] Check if ITVRecord has null fields
   - [ ] Verify _buildRecord called with penultima/ultima objects
   - [ ] Check if data table is rendering null values as empty

---

## 🚀 Next Steps

1. **Upload 8869MDV.pdf to live app**
2. **Open browser console (F12)**
3. **Check debug logs**
4. **Report findings:**
   - How many valid inspections found?
   - Were any skipped? Why?
   - Does "Using last 2" message appear?
   - Are TRA020 fields still empty?

---

## 📝 Live System Info

**URL:** https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai  
**Proxy:** Running on port 5060  
**Backend:** Running on port 5061  
**Build:** Latest with debug logging  
**Commit:** a22efb6 - debug: Add detailed logging for ITV validation process

---

**🔍 PLEASE CHECK BROWSER CONSOLE AND REPORT WHAT YOU SEE!**

The debug logs will tell us exactly where the data flow is breaking.
