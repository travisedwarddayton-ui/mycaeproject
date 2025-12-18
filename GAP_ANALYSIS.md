# Gap Analysis: Current Implementation vs. TRA010/TRA020/TRA050 Requirements

**Date**: 2025-12-18
**Project**: CAE Express Web - Spanish Transport Authorization System

---

## Executive Summary

The current codebase implements a **simplified CAE eligibility checker** focused on basic ITV validation. However, the requirements document specifies a comprehensive **TRA010/TRA020/TRA050 transport authorization system** with complex business rules, PDF processing, and distance calculations.

### Current State: 🟡 30% Complete
- ✅ Basic CAE eligibility validation (simplified)
- ✅ PDF file upload UI
- ✅ Results table display
- ❌ **Missing**: TRA020 core functionality (distance calculations, ownership tracking)
- ❌ **Missing**: TRA010 authorization validation
- ❌ **Missing**: TRA050 requirements
- ❌ **Missing**: Gemini PDF extraction integration
- ❌ **Missing**: Backend API integration

---

## Critical Gaps by Priority

### 🔴 HIGH PRIORITY GAPS (Blocking Core Functionality)

#### 1. **TRA020 Data Model - MISSING**
**Current**: Simple `ITVData` model with 9 fields
```dart
class ITVData {
  String matricula;
  String bastidor;
  DateTime? fechaInspeccion;
  DateTime? proximaITV;
  String resultado;
  int mma;
  String tipoVehiculo;
  bool esServicioPublico;
  String? nombreArchivo;
}
```

**Required**: Comprehensive DGT vehicle data with 200+ fields
- ❌ `titular_actual` (current owner)
- ❌ `historial_titulares` (ownership history with dates)
- ❌ `renting_arrendamiento` (rental contracts, arrendatario history)
- ❌ `estado_administrativo.bajas` (decommissioning records)
- ❌ `itv.historial_inspecciones` (full inspection history with km readings)
- ❌ `kilometraje.lecturas` (odometer history)
- ❌ All fields from `GRECERT_PROCESSOR_REQUIREMENTS.md` schema

**Impact**: Cannot perform TRA020 eligibility checks or distance calculations

---

#### 2. **TRA020 Business Rules - NOT IMPLEMENTED**
**Current**: Only checks basic CAE rules:
- ✅ Resultado FAVORABLE
- ✅ MMA > 3,500 kg or special service
- ✅ ITV within 13 months

**Required**: 9 complex business rules (BR-001 to BR-009)
- ❌ **BR-001**: Client ownership validation against master list
- ❌ **BR-002**: Renting status check (Sí/No)
- ❌ **BR-002a**: Current renter validation
- ❌ **BR-002b**: 14-month rental requirement
- ❌ **BR-003**: Historical ownership tracking
- ❌ **BR-004**: Post-2023 ownership rule (01/01/2023 cutoff)
- ❌ **BR-005**: Filter DESFAVORABLE/NEGATIVO inspections
- ❌ **BR-006**: Skip decreasing odometer readings
- ❌ **BR-007**: Distance calculations (km ITVs, Días entre, km 1 año)
- ❌ **BR-008**: National km = Total km - International km
- ❌ **BR-009**: Tachograph integration

**Impact**: Cannot determine vehicle eligibility per TRA020 requirements

---

#### 3. **TRA020 Distance Calculation Engine - MISSING**
**Current**: No distance calculation logic

**Required**: Complex multi-step calculations
```
Formula: km 1 año = (km ITVs / Días entre) × 365

Steps:
1. Find last 2 FAVORABLE inspections
2. Skip DESFAVORABLE/NEGATIVO results
3. Detect and skip decreasing odometer readings
4. Calculate: km ITVs = Lectura última - Lectura penúltima
5. Calculate: Días entre = Fecha última - Fecha penúltima (days)
6. Calculate: km 1 año = (km ITVs / Días entre) × 365
7. Subtract: km nac = km 1 año - km int
```

**Missing Components**:
- ❌ Inspection history parser
- ❌ Result filtering logic (BR-005)
- ❌ Odometer anomaly detection (BR-006)
- ❌ Date difference calculator
- ❌ Annual extrapolation formula
- ❌ International km integration

**Impact**: Cannot generate TRA020 output table

---

#### 4. **PDF Extraction - INCOMPLETE**
**Current**: Basic regex extraction in `pdf_extractor_service.dart`
- ✅ Extracts: matricula, bastidor, fecha, resultado, MMA, tipo
- ❌ Hardcoded patterns for ReportLab demo PDFs only

**Required**: Gemini 2.5 Pro API integration
- ❌ No Gemini API integration
- ❌ No extraction of ownership history
- ❌ No extraction of renting contracts
- ❌ No extraction of BAJAS records
- ❌ No extraction of full inspection history with km
- ❌ No extraction of `historial_titulares` dates
- ❌ No handling of multi-page PDFs
- ❌ No handling of scanned/image PDFs

**Current Code Location**: `lib/services/pdf_extractor_service.dart`
**Required**: Backend API call to `/api/extract-pdf` with Gemini processing

**Impact**: Cannot extract 95% of required TRA020 data fields

---

#### 5. **TRA020 Output Table - NOT IMPLEMENTED**
**Current**: Generic results table with CAE eligibility

**Required**: 11-column TRA020 table (Spanish format)
| Matrícula | Fecha penúlti | Lectura k | Fecha últ | Lectura k | Días entre | km ITVs | km 1 año | km int | km nac | Comentarios |
|-----------|---------------|-----------|-----------|-----------|------------|---------|----------|--------|--------|-------------|

**Missing**:
- ❌ Table structure with 11 columns
- ❌ Spanish date format (DD/MM/YYYY)
- ❌ Thousands separator formatting (e.g., "711.581")
- ❌ Spanish comments generation
- ❌ Excel export matching template

**Impact**: Cannot deliver TRA020 reports to users

---

#### 6. **Inspection Result Filtering - NOT IMPLEMENTED**
**Current**: Only checks if latest result is FAVORABLE

**Required**: Advanced filtering logic
- ❌ **BR-005**: Iterate through inspection history, skip DESFAVORABLE/NEGATIVO
- ❌ **BR-006**: Detect and skip decreasing km readings
- ❌ Find "last 2 valid favorable inspections"
- ❌ Handle edge cases: <2 inspections, all unfavorable, etc.

**Example Logic**:
```dart
List<Inspection> getValidInspections(List<Inspection> all) {
  // 1. Filter out DESFAVORABLE and NEGATIVO
  var favorable = all.where((i) => i.resultado == 'FAVORABLE');
  
  // 2. Sort by date descending
  var sorted = favorable.toList()..sort((a, b) => b.fecha.compareTo(a.fecha));
  
  // 3. Skip decreasing odometer
  var valid = <Inspection>[];
  int? lastKm;
  for (var inspection in sorted) {
    if (lastKm == null || inspection.kilometros < lastKm) {
      valid.add(inspection);
      lastKm = inspection.kilometros;
    }
  }
  
  return valid.take(2).toList();
}
```

**Impact**: Incorrect distance calculations

---

### 🟡 MEDIUM PRIORITY GAPS (Required for Production)

#### 7. **TRA010 Economic Capacity Calculator - MISSING**
**Current**: No TRA010 functionality

**Required**: Calculate authorization costs
```
Heavy vehicle formula (>3.5t or international):
  Cost = 9,000€ (first) + 5,000€ × (additional vehicles)

Light vehicle formula (2.5-3.5t, national only):
  Cost = 900€ × total vehicles (no base 9,000€)

Very light vehicles (<2.5t):
  Cost = 0€ (exempt)
```

**Missing**:
- ❌ Fleet composition analyzer
- ❌ MMA-based cost calculator
- ❌ International vs. national transport detector
- ❌ Economic justification validator

**Impact**: Cannot validate TRA010 applications

---

#### 8. **TRA010 Vehicle Eligibility - MISSING**
**Current**: No TRA010 validation

**Required**: Multi-criteria eligibility check
- ❌ Ownership type validation (owned, financial lease, ordinary lease)
- ❌ Vehicle age limits (<5 months for new, <12 years for autónomos)
- ❌ ITV validity check
- ❌ Insurance validation
- ❌ Environmental label check (ECO, etc.)
- ❌ Pending recall detection
- ❌ Spanish registration requirement

**Impact**: Cannot process TRA010 applications

---

#### 9. **Spanish Comment Generator - MISSING**
**Current**: Generic English error messages

**Required**: Context-aware Spanish comments
- ❌ "El vehículo no es susceptible de generar CAEs"
- ❌ "Vehículo de baja del DD/MM/YYYY hasta el DD/MM/YYYY"
- ❌ Ownership change notifications
- ❌ Rental period validation messages

**Example Logic**:
```dart
String generateComment(VehicleData data) {
  if (!isEligible(data)) {
    return "El vehículo no es susceptible de generar CAEs";
  }
  
  if (data.hasBajas && data.bajas.any((b) => b.after(DateTime(2023, 1, 1)))) {
    var baja = data.bajas.first;
    return "Vehículo de baja del ${formatDate(baja.start)} hasta el ${formatDate(baja.end)}";
  }
  
  return "";
}
```

**Impact**: Non-compliant TRA020 reports

---

#### 10. **Client Master List Validator - MISSING**
**Current**: No client database

**Required**: BR-001 ownership validation
- ❌ Client NIF/CIF database
- ❌ Client company name lookup
- ❌ Related company detection
- ❌ Ownership matching algorithm
- ❌ Manual override interface for unrecognized owners

**Impact**: Cannot determine vehicle eligibility automatically

---

#### 11. **Backend API Integration - NOT CONNECTED**
**Current**: 100% client-side app, no backend calls

**Required**: Flask backend integration
- ❌ `/api/extract-pdf` endpoint (Gemini extraction)
- ❌ `/api/save-lead` endpoint
- ❌ `/api/leads` endpoint (user leads)
- ❌ `/api/processor/all-leads` endpoint (Grecert dashboard)
- ❌ `/api/upload` endpoint (combined upload + save)
- ❌ Authentication/session management
- ❌ MongoDB/Firestore database connection

**Required Environment**:
```
MONGODB_URI=REDACTED_DB_URI
GEMINI_API_KEY=your_gemini_api_key_here
REDIS_HOST=redis-17420.c328.europe-west3-1.gce.cloud.redislabs.com
REDIS_PASSWORD=REDACTED_REDIS_CRED
```

**Impact**: Cannot process real PDFs or persist data

---

### 🟢 LOW PRIORITY GAPS (Nice to Have)

#### 12. **TRA050 Requirements - UNDEFINED**
**Current**: Not implemented
**Required**: Requirements not specified in documentation
**Impact**: Cannot complete TRA050 tasks (scope unclear)

---

## Feature Comparison Matrix

| Feature | Current | Required | Gap |
|---------|---------|----------|-----|
| **Data Models** |
| Basic ITV data | ✅ | ✅ | ✅ Complete |
| Full DGT schema | ❌ | ✅ | 🔴 200+ fields missing |
| Ownership history | ❌ | ✅ | 🔴 Missing |
| Renting contracts | ❌ | ✅ | 🔴 Missing |
| BAJAS records | ❌ | ✅ | 🔴 Missing |
| Inspection history | ❌ | ✅ | 🔴 Missing |
| **Business Rules** |
| CAE eligibility | ✅ | ✅ | 🟡 Simplified only |
| TRA020 BR-001 to BR-009 | ❌ | ✅ | 🔴 0/9 implemented |
| TRA010 validation | ❌ | ✅ | 🔴 Missing |
| Client ownership check | ❌ | ✅ | 🔴 Missing |
| 14-month rental rule | ❌ | ✅ | 🔴 Missing |
| Post-2023 cutoff | ❌ | ✅ | 🔴 Missing |
| **Calculations** |
| Distance formulas | ❌ | ✅ | 🔴 Missing |
| km 1 año extrapolation | ❌ | ✅ | 🔴 Missing |
| International km subtraction | ❌ | ✅ | 🔴 Missing |
| Economic capacity | ❌ | ✅ | 🔴 Missing |
| **PDF Processing** |
| Basic extraction | 🟡 | ✅ | 🟡 Demo only |
| Gemini API integration | ❌ | ✅ | 🔴 Missing |
| Full field extraction | ❌ | ✅ | 🔴 <5% of fields |
| Multi-page handling | ❌ | ✅ | 🔴 Missing |
| **Output** |
| Results table | ✅ | ✅ | 🟡 Wrong format |
| TRA020 11-column table | ❌ | ✅ | 🔴 Missing |
| Spanish comments | ❌ | ✅ | 🔴 Missing |
| Excel export | 🟡 | ✅ | 🟡 Wrong format |
| **Backend** |
| API integration | ❌ | ✅ | 🔴 Missing |
| Database persistence | ❌ | ✅ | 🔴 Missing |
| Authentication | ❌ | ✅ | 🔴 Missing |
| Processor dashboard | ❌ | ✅ | 🔴 Missing |

---

## Architecture Gaps

### Current Architecture
```
┌─────────────────────────────────────┐
│   Flutter Web App (Client-Side)    │
│                                     │
│  ┌──────────────────────────────┐  │
│  │  PDF Upload (file_picker)    │  │
│  └────────────┬─────────────────┘  │
│               ▼                     │
│  ┌──────────────────────────────┐  │
│  │  Basic Regex Extraction      │  │
│  │  (pdf_extractor_service)     │  │
│  └────────────┬─────────────────┘  │
│               ▼                     │
│  ┌──────────────────────────────┐  │
│  │  Simple CAE Validation       │  │
│  │  (cae_validator_service)     │  │
│  └────────────┬─────────────────┘  │
│               ▼                     │
│  ┌──────────────────────────────┐  │
│  │  Results Table Display       │  │
│  │  (results_table widget)      │  │
│  └──────────────────────────────┘  │
└─────────────────────────────────────┘

🔴 MISSING: Backend, Database, Gemini API
```

### Required Architecture
```
┌─────────────────────────────────────┐
│   Flutter Web App (Frontend)       │
│                                     │
│  ┌──────────────────────────────┐  │
│  │  PDF Upload                  │  │
│  └────────────┬─────────────────┘  │
└───────────────┼─────────────────────┘
                │ HTTP POST /api/upload
                ▼
┌─────────────────────────────────────┐
│   Flask Backend (Python)            │
│                                     │
│  ┌──────────────────────────────┐  │
│  │  Gemini 2.5 Pro API          │  │
│  │  Full PDF Extraction         │  │
│  │  (200+ fields)               │  │
│  └────────────┬─────────────────┘  │
│               ▼                     │
│  ┌──────────────────────────────┐  │
│  │  TRA020 Business Rules       │  │
│  │  Engine (BR-001 to BR-009)   │  │
│  └────────────┬─────────────────┘  │
│               ▼                     │
│  ┌──────────────────────────────┐  │
│  │  Distance Calculator         │  │
│  │  (km 1 año formulas)         │  │
│  └────────────┬─────────────────┘  │
│               ▼                     │
│  ┌──────────────────────────────┐  │
│  │  MongoDB/Firestore           │  │
│  │  Lead Persistence            │  │
│  └──────────────────────────────┘  │
└─────────────────────────────────────┘
                │ JSON Response
                ▼
┌─────────────────────────────────────┐
│   Frontend: TRA020 Table Display   │
└─────────────────────────────────────┘
```

---

## Code Location Mapping

| Component | Current Location | Required Location | Status |
|-----------|------------------|-------------------|--------|
| Data models | `lib/models/itv_data.dart` | `lib/models/tra020_vehicle.dart` | 🔴 Need new model |
| CAE validation | `lib/services/cae_validator_service.dart` | `lib/services/tra020_validator.dart` | 🔴 Need new service |
| PDF extraction | `lib/services/pdf_extractor_service.dart` | Backend: `api/extract_pdf.py` | 🔴 Move to backend |
| Distance calc | N/A | `lib/services/tra020_calculator.dart` | 🔴 Missing |
| Business rules | N/A | `lib/services/tra020_rules_engine.dart` | 🔴 Missing |
| Backend API | N/A | `backend/app.py` | 🔴 Missing |
| Database | N/A | `backend/database.py` | 🔴 Missing |
| TRA010 logic | N/A | `lib/services/tra010_validator.dart` | 🔴 Missing |

---

## Recommended Implementation Order

### Phase 1: Foundation (Week 1)
1. ✅ Create comprehensive TRA020 data model
2. ✅ Set up Flask backend skeleton
3. ✅ Integrate Gemini API for PDF extraction
4. ✅ Create MongoDB connection
5. ✅ Implement basic `/api/extract-pdf` endpoint

### Phase 2: TRA020 Core (Week 2)
6. ✅ Implement BR-001 to BR-006 business rules
7. ✅ Build distance calculation engine
8. ✅ Create inspection filtering logic
9. ✅ Implement Spanish comment generator
10. ✅ Build TRA020 output table generator

### Phase 3: Integration (Week 3)
11. ✅ Connect Flutter frontend to backend API
12. ✅ Implement `/api/save-lead` endpoint
13. ✅ Build user authentication
14. ✅ Create processor dashboard endpoint
15. ✅ Add Excel export with correct format

### Phase 4: TRA010 (Week 4)
16. ✅ Implement TRA010 data model
17. ✅ Build economic capacity calculator
18. ✅ Add vehicle eligibility validation
19. ✅ Create TRA010 UI screens

### Phase 5: Polish (Week 5)
20. ✅ Add TRA050 (when requirements defined)
21. ✅ Comprehensive testing
22. ✅ Performance optimization
23. ✅ Documentation
24. ✅ Deployment

---

## Critical Risks

### 🔴 HIGH RISK
1. **Gemini API Extraction Accuracy**: Requirements specify >95% accuracy
   - Mitigation: Implement validation layer, manual review flagging
   
2. **Complex Business Rules**: 9 interconnected rules with edge cases
   - Mitigation: Unit tests for each rule, integration tests for combinations

3. **Date Handling**: 01/01/2023 cutoff, 14-month calculations, date parsing
   - Mitigation: Use standardized date library, timezone handling

### 🟡 MEDIUM RISK
4. **Client Master List Maintenance**: Keeping NIF/CIF database current
   - Mitigation: Admin interface for client management, fuzzy matching

5. **Performance**: Processing 200+ vehicles with complex calculations
   - Mitigation: Backend processing, job queue, caching

---

## Success Metrics

### Completion Criteria
- ✅ Extract ALL 200+ DGT fields from ITV PDFs
- ✅ Implement all 9 TRA020 business rules with 100% accuracy
- ✅ Generate TRA020 table matching exact Excel template format
- ✅ Process 200+ vehicles in <10 minutes
- ✅ 95%+ automatic client ownership recognition
- ✅ Zero false positives on eligibility
- ✅ Spanish comments for all edge cases

### Current Progress: 30%
- ✅ 30% UI/UX complete
- 🟡 10% Data models complete
- ❌ 0% TRA020 business rules
- ❌ 0% Distance calculations
- ❌ 0% Backend integration
- 🟡 5% PDF extraction (demo only)

---

## Conclusion

The current codebase is a **proof-of-concept CAE validator** that demonstrates UI/UX patterns but lacks the core TRA020/TRA010 functionality required by the specification. Approximately **70% of the system** needs to be built from scratch, including:

- Backend API with Gemini integration
- Comprehensive data models
- Complex business rules engine
- Distance calculation formulas
- Database persistence
- TRA020 output generation

**Recommended Action**: Start with Phase 1 (Foundation) to establish backend infrastructure and Gemini PDF extraction before building TRA020 business logic.

---

**Generated**: 2025-12-18
**Analyst**: Claude AI Assistant
**Review Status**: Ready for Development Team Review
