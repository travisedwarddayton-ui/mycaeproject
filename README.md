# CAE Express TRA020 - Complete Documentation

**100% Automatic Spanish ITV PDF Processing → TRA020 Table + Eligibility + Comments**

## 🎯 What This App Does

CAE Express TRA020 is a **Flutter Web application** that automatically processes Spanish ITV (Inspección Técnica de Vehículos) PDF reports and generates the exact TRA020 table required by verifiers for CAE (Certificados de Ahorro Energético) eligibility determination.

**Key Features:**
- ✅ 100% offline processing (no backend required)
- ✅ Drag & drop or click to select multiple PDF files
- ✅ Automatic 6-step validation logic (exact requirements)
- ✅ Generate exact Excel (.xlsx) matching verifier's template
- ✅ Generate professional PDF report with logo, totals, and comments
- ✅ Edit "km int" column manually for tachograph data
- ✅ Fully responsive Material 3 design in Spanish

---

## 🚀 Quick Start

### Prerequisites
- Flutter 3.24+ installed
- Chrome, Edge, Firefox, or Safari browser

### Installation & Running

```bash
# 1. Navigate to project directory
cd flutter_app_tra020

# 2. Install dependencies
flutter pub get

# 3. Run the app in Chrome
flutter run -d chrome

# Alternative: Build for production
flutter build web --release
```

The app will open in your default browser at `http://localhost:XXXXX`

---

## 📊 The Exact 12-Column TRA020 Table

| Column # | Column Name | Description | Calculation |
|----------|-------------|-------------|-------------|
| 1 | **Matrícula** | Vehicle registration number | Extracted from PDF |
| 2 | **Fecha penúltima** | Date of second-to-last ITV | Extracted from inspection history |
| 3 | **Lectura km penúltima** | Odometer reading at second-to-last ITV | Extracted from inspection history |
| 4 | **Fecha última** | Date of last ITV | Extracted from inspection history |
| 5 | **Lectura km última** | Odometer reading at last ITV | Extracted from inspection history |
| 6 | **Días entre** | Days between the two ITVs | (Fecha última - Fecha penúltima).days |
| 7 | **km ITV** | Kilometers driven between ITVs | Lectura última - Lectura penúltima |
| 8 | **km 1 año** | Annualized kilometers | (km ITV / Días entre) × 365 |
| 9 | **km int** | International kilometers | User editable (default: 0) |
| 10 | **km nac** | National kilometers | km 1 año - km int |
| 11 | **Comentarios** | Validation comments | Auto-generated based on eligibility |
| 12 | **Estado** | Eligibility status | Elegible / No elegible |

---

## 🔍 6-Step Automated Validation Logic

The app follows **exact validation steps in this order** (no exceptions):

### **STEP 1: Titularity Check**
- **Extract:** Current owner (Titular) name and CIF from PDF
- **Action:** Check if owner matches `clients.json` list (exact or fuzzy match)
- **Result:**
  - ✅ **Match found** → Proceed to Step 4
  - ❌ **No match** → Proceed to Step 2

---

### **STEP 2: Renting / Historial de Titulares**

#### **2A: If Renting = "Sí"**
- **Extract:** Arrendatario (lessee) name and rental period
- **Check:**
  1. Is Arrendatario a client or related to client?
  2. Is rental duration ≥ 14 months (≥ 426 days) with no gaps > 30 days?
- **Result:**
  - ✅ **Both conditions met** → Proceed to Step 4
  - ❌ **Fail** → **Comentarios:** "Alquiler <14 meses o sin relación con cliente → No susceptible de CAE" → **Estado:** No elegible (red)

#### **2B: If Renting = "No"**
- **Check:** "Historial de Titulares" section
- **Find:** When did client become owner?
- **Calculate:** Days since client ownership started
- **Result:**
  - ✅ **≥ 14 months (426 days)** → Proceed to Step 4
  - ❌ **< 14 months** → **Comentarios:** "Titularidad cliente <14 meses → No susceptible de CAE" → **Estado:** No elegible (red)
  - ❌ **No client ownership found** → **Comentarios:** "Sin relación con cliente → No susceptible de CAE" → **Estado:** No elegible (red)

---

### **STEP 3: Bajas (Deregistrations) After 01/01/2023**
- **Check:** Any "Baja" (vehicle deregistration) starting on or after **01/01/2023**
- **Result:**
  - ✅ **No baja found** → Continue to Step 4
  - ⚠️ **Baja found** → **Add to Comentarios:** "Vehículo de baja del DD/MM/YYYY hasta el DD/MM/YYYY"
    - **Note:** Still calculate km, but verifier will decide eligibility

---

### **STEP 4: Select Two Valid ITV Registers**

**Process (from inspection table, newest first):**
1. **Discard** any row with `Resultado = "DESFAVORABLE"` or `"NEGATIVA"`
2. **Discard** any row where km is **lower** than the row above it (odometer rollback)
3. **Select** the last two remaining rows:
   - **Última:** Most recent valid ITV
   - **Penúltima:** Second most recent valid ITV

**Result:**
- ✅ **Two valid ITVs found** → Proceed to Step 5
- ❌ **Less than two valid ITVs** → **Comentarios:** "Sin dos lecturas ITV favorables crecientes → No susceptible de CAE" → **Estado:** No elegible (red)

---

### **STEP 5: Calculations (Exact Formulas)**

Perform these calculations exactly as shown:

```
Días entre = (Fecha última - Fecha penúltima).days
km ITV = (Lectura última - Lectura penúltima)
km 1 año = km ITV / Días entre × 365  (rounded to nearest integer)
km int = 0  (default, user can edit this column manually)
km nac = km 1 año - km int
```

**Example:**
- Fecha penúltima: 11/12/2023, Lectura: 573,881 km
- Fecha última: 02/12/2024, Lectura: 615,070 km
- **Días entre:** 357 days
- **km ITV:** 41,189 km
- **km 1 año:** 41,189 / 357 × 365 = **42,146 km**
- **km int:** 0 km (editable)
- **km nac:** 42,146 km

---

### **STEP 6: Post-2023 Ownership Flag**

**Check:** Did client become owner or renter on or after **01/01/2023**?
- **Look at:** Historial de Titulares or Renting start date
- **Result:**
  - ✅ **Ownership/rental started ≥ 01/01/2023** → **Add to Comentarios:** "Titular/arrendatario desde DD/MM/YYYY (post-2023) → ahorros parciales"
  - ✅ **Ownership started before 2023** → No additional comment

**Final Result:**
- If all steps passed → **Estado:** Elegible (green)
- Comments field contains all relevant flags

---

## 📂 Client List Configuration

The app uses `assets/clients.json` to match vehicle owners/lessees with your clients.

### Format:

```json
{
  "clients": [
    {
      "name": "TRANSPORTES GONZÁLEZ SL",
      "cif": "B12345678",
      "aliases": ["TRANSPORTES GONZALEZ", "TRANSP GONZALEZ", "GONZALEZ SL"]
    }
  ]
}
```

### Adding Your Clients:

1. Open `assets/clients.json`
2. Add your client entries following the format above
3. Include **common variations** in `aliases` for fuzzy matching
4. Rebuild the app: `flutter build web --release`

**Matching Rules:**
- Exact CIF match (highest priority)
- Exact name match (case-insensitive)
- Fuzzy name match using aliases

---

## 📥 Export Features

### 1️⃣ Excel Export (.xlsx)
**Button:** "Descargar Excel idéntico al del verificador"

**Output:**
- File name: `TRA020_YYYYMMDD_HHMMSS.xlsx`
- **Exact format** matching verifier's template
- Color-coded rows (green = eligible, red = not eligible)
- Header row with blue background
- Totals row at bottom showing:
  - Total vehicles processed
  - Eligible vehicles count
  - Sum of km nac (national kilometers)

**Use case:** Submit directly to CAE verifier

---

### 2️⃣ PDF Report
**Button:** "Descargar informe PDF bonito"

**Output:**
- File name: `Informe_TRA020_YYYYMMDD_HHMMSS.pdf`
- Professional landscape-oriented report with:
  - Logo and header
  - Summary dashboard with totals
  - Full 12-column table (color-coded)
  - Footer notes explaining validation criteria
  - Page numbers

**Use case:** Internal reporting, client presentations

---

## ✏️ Editing "km int" (International Kilometers)

The **"km int"** column (Column 9) is **user-editable** for cases where you have tachograph data showing international travel.

### How to Edit:

1. Click on any **km int** cell in the table (has an edit icon 🖊️)
2. Enter the international kilometers
3. Click "Guardar"
4. **"km nac"** automatically recalculates: `km nac = km 1 año - km int`

**Default value:** 0 km (all kilometers assumed national)

---

## 🧪 Testing the App

### Test Scenarios Included:

The `assets/samples/` directory contains 10 test PDFs covering all validation scenarios:

#### ✅ **Eligible (5 PDFs):**
1. `tra020_sample_01_eligible.pdf` - Clean client owner
2. `tra020_sample_02_eligible_renting.pdf` - Renting ≥ 14 months
3. `tra020_sample_03_eligible_historial.pdf` - Historial titulares ≥ 14 months
4. `tra020_sample_04_eligible_post2023.pdf` - Post-2023 ownership (partial savings)
5. `tra020_sample_05_eligible_clean.pdf` - Clean with 4 ITVs

#### ❌ **Not Eligible (5 PDFs):**
6. `tra020_sample_06_not_eligible_renting_short.pdf` - Renting < 14 months
7. `tra020_sample_07_not_eligible_baja.pdf` - Baja after 01/01/2023
8. `tra020_sample_08_not_eligible_desfavorable.pdf` - DESFAVORABLE result
9. `tra020_sample_09_not_eligible_rollback.pdf` - Odometer rollback
10. `tra020_sample_10_not_eligible_no_client.pdf` - Not client owner

### Testing Steps:

1. Run the app: `flutter run -d chrome`
2. Click "Seleccionar PDFs"
3. Navigate to `assets/samples/` and select all 10 PDFs
4. Verify:
   - **5 vehicles** marked as "Elegible" (green)
   - **5 vehicles** marked as "No elegible" (red)
   - Comments correctly explain why each vehicle is/isn't eligible
5. Download Excel and PDF reports to verify export formatting

---

## 🛠️ Troubleshooting

### Issue: "Error al cargar la lista de clientes"
**Solution:** Ensure `assets/clients.json` exists and is properly formatted JSON

### Issue: PDFs not processing
**Solution:** 
- Verify PDFs are genuine Spanish ITV reports
- Check console for extraction errors
- Ensure PDFs contain text (not scanned images)

### Issue: Wrong eligibility results
**Solution:**
- Review `clients.json` - ensure CIF and aliases match PDF exactly
- Check PDF has complete "Historial de Titulares" section
- Verify rental period format in PDF

### Issue: Excel/PDF download not working
**Solution:**
- Use a modern browser (Chrome, Edge, Firefox, Safari)
- Check browser's download settings
- Disable popup blockers for the app

---

## 📋 Requirements Summary

✅ **App Name:** CAE Express TRA020  
✅ **Platform:** Flutter Web only (100% offline, no backend)  
✅ **Language:** Spanish only  
✅ **Design:** Material 3, fully responsive  

✅ **Core Features:**
- Drag & drop or file picker for multiple PDFs
- Exact 12-column TRA020 table matching Excel format
- 6-step automated validation logic (no exceptions)
- Summary dashboard with totals
- Excel export (.xlsx) identical to verifier's template
- PDF report with logo, totals, comments
- Editable "km int" column

✅ **Validation Logic:** 100% implemented
- Step 1: Titularity check
- Step 2: Renting / Historial >= 14 months
- Step 3: Bajas after 01/01/2023
- Step 4: Two valid ITVs (FAVORABLE, no rollback)
- Step 5: Exact calculations (Días, km ITV, km 1 año, km nac)
- Step 6: Post-2023 ownership flag

✅ **Test Data:** 10 sample PDFs (5 eligible, 5 not eligible)  
✅ **Documentation:** Complete README with validation explanation  

---

## 📞 Support

For issues or questions:
1. Review the **6-Step Validation Logic** section above
2. Check **Troubleshooting** section
3. Verify `clients.json` configuration
4. Test with provided sample PDFs first

---

## 📄 License

This is a private tool for internal use. Do not distribute without authorization.

---

**Generated:** CAE Express TRA020 - Complete automated ITV processing for CAE eligibility determination
