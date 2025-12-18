# TRA010/TRA020/TRA050 Implementation Priority Guide

**Date**: 2025-12-18
**Status**: Gap Analysis Complete - Ready for Implementation Planning
**Pull Request**: https://github.com/travisedwarddayton-ui/mycaeproject/pull/1

---

## Executive Summary

After analyzing the requirements from the Genspark agent conversation and the current codebase, I've identified **12 major gaps** that need to be addressed. The current implementation is approximately **30% complete** and focuses primarily on basic CAE eligibility checking with a Flutter web UI.

**Critical Finding**: The requirements specify a comprehensive **TRA020 transport authorization system** with complex distance calculations, ownership validation, and business rules - **70% of this functionality is missing**.

---

## Quick Reference: What's Missing

### ✅ What We Have (30%)
- Basic Flutter web UI with drag-and-drop
- Simple ITV data model (9 fields)
- Basic CAE eligibility validation (FAVORABLE check, MMA check, 13-month rule)
- Results table display
- PDF/CSV export (wrong format)
- Demo sample PDFs

### ❌ What We Need (70%)
- **TRA020 Core**: Distance calculation engine, business rules BR-001 to BR-009
- **Comprehensive Data Model**: 200+ DGT fields (ownership history, renting, BAJAS)
- **Backend API**: Gemini PDF extraction, MongoDB persistence, Flask endpoints
- **TRA010 System**: Authorization validation, economic capacity calculator
- **Advanced Logic**: Inspection filtering, odometer anomaly detection, Spanish comments

---

## Implementation Priority Matrix

### 🔴 CRITICAL PATH (Must Do First)

#### Priority 1: Backend Infrastructure (Week 1)
**Why First**: Everything depends on this foundation

```
Tasks:
1. Create Flask backend (app.py)
2. Integrate Gemini 2.5 Pro API for PDF extraction
3. Connect to MongoDB (existing connection string provided)
4. Implement /api/extract-pdf endpoint
5. Deploy backend and test PDF → JSON extraction

Dependencies: None
Blocks: Everything else
Effort: 3-5 days
Risk: MEDIUM (Gemini API accuracy unknown)
```

**Files to Create**:
- `backend/app.py` - Flask application
- `backend/services/gemini_extractor.py` - Gemini API integration
- `backend/database.py` - MongoDB connection
- `backend/requirements.txt` - Python dependencies

**Success Criteria**:
- ✅ Extract all 200+ DGT fields from ITV PDF
- ✅ Return structured JSON matching schema
- ✅ Save to MongoDB leads collection
- ✅ Process time < 30 seconds per PDF

---

#### Priority 2: TRA020 Data Model (Week 1)
**Why Next**: Required for all TRA020 logic

```
Tasks:
1. Create comprehensive TRA020Vehicle model (200+ fields)
2. Add ownership history tracking
3. Add renting/arrendamiento structures
4. Add BAJAS records
5. Add full inspection history with kilometros

Dependencies: Backend infrastructure
Blocks: Business rules, calculations
Effort: 2-3 days
Risk: LOW
```

**Files to Create**:
- `lib/models/tra020_vehicle.dart` - Full DGT schema
- `lib/models/ownership_history.dart` - Titulares tracking
- `lib/models/renting_contract.dart` - Rental data
- `lib/models/inspection.dart` - ITV history with km

**Success Criteria**:
- ✅ Model matches GRECERT_PROCESSOR_REQUIREMENTS.md schema
- ✅ Parses Gemini API response
- ✅ Includes all required fields for TRA020 calculations

---

#### Priority 3: TRA020 Business Rules Engine (Week 2)
**Why Critical**: Core eligibility determination

```
Tasks:
1. Implement BR-001: Client ownership validation
2. Implement BR-002: Renting status check
3. Implement BR-002a: Current renter validation
4. Implement BR-002b: 14-month rental requirement
5. Implement BR-003: Historical ownership tracking
6. Implement BR-004: Post-2023 ownership rule
7. Implement BR-005: Filter DESFAVORABLE/NEGATIVO
8. Implement BR-006: Skip decreasing odometer
9. Implement BR-007-009: Distance calculations

Dependencies: TRA020 data model
Blocks: Output generation
Effort: 5-7 days
Risk: HIGH (Complex logic with edge cases)
```

**Files to Create**:
- `lib/services/tra020_rules_engine.dart` - Business rules
- `lib/services/tra020_validator.dart` - Eligibility checks
- `backend/services/tra020_processor.py` - Backend validation

**Success Criteria**:
- ✅ All 9 rules pass unit tests
- ✅ 95%+ automatic client recognition (BR-001)
- ✅ Zero false positives on eligibility
- ✅ Correctly handles edge cases (no owner, multiple BAJAS, etc.)

---

#### Priority 4: Distance Calculation Engine (Week 2)
**Why Critical**: Required for TRA020 output table

```
Formula Implementation:
1. Filter valid inspections (FAVORABLE only)
2. Skip decreasing km readings
3. Find last 2 valid inspections
4. Calculate: km ITVs = Lectura última - Lectura penúltima
5. Calculate: Días entre = date difference in days
6. Calculate: km 1 año = (km ITVs / Días entre) × 365
7. Calculate: km nac = km 1 año - km int

Dependencies: TRA020 data model, BR-005, BR-006
Blocks: Output table generation
Effort: 2-3 days
Risk: MEDIUM (Date handling, edge cases)
```

**Files to Create**:
- `lib/services/tra020_calculator.dart` - Distance formulas
- `lib/services/inspection_filter.dart` - BR-005/BR-006 logic

**Success Criteria**:
- ✅ Calculations match manual Excel results exactly
- ✅ Handles <2 valid inspections gracefully
- ✅ Correctly extrapolates to 365 days
- ✅ Skips all invalid inspections

---

#### Priority 5: TRA020 Output Table (Week 2-3)
**Why Critical**: Final deliverable format

```
Tasks:
1. Create 11-column table structure
2. Implement Spanish date formatting (DD/MM/YYYY)
3. Add thousands separators for km (e.g., "711.581")
4. Generate Spanish comments
5. Excel export matching template

Dependencies: Distance calculations, business rules
Blocks: User acceptance
Effort: 2-3 days
Risk: LOW
```

**Files to Create**:
- `lib/widgets/tra020_results_table.dart` - 11-column display
- `lib/services/tra020_export.dart` - Excel generation
- `lib/services/spanish_comment_generator.dart` - Comments

**Success Criteria**:
- ✅ Matches screenshot table exactly
- ✅ Spanish comments for all edge cases
- ✅ Excel export opens in Excel with correct formatting

---

### 🟡 HIGH PRIORITY (Must Do Soon)

#### Priority 6: Frontend-Backend Integration (Week 3)
```
Tasks:
1. Replace client-side PDF extraction with API calls
2. Add HTTP service to call /api/extract-pdf
3. Implement authentication/session management
4. Connect to /api/save-lead endpoint
5. Add loading states and error handling

Effort: 2-3 days
Risk: LOW
```

---

#### Priority 7: Client Master List (Week 3)
```
Tasks:
1. Create client database (NIF/CIF, company names)
2. Implement fuzzy matching for ownership validation
3. Add admin UI for client management
4. Handle related companies

Effort: 2-3 days
Risk: MEDIUM (Data quality)
```

---

#### Priority 8: TRA010 Implementation (Week 4)
```
Tasks:
1. Create TRA010 data models
2. Implement economic capacity calculator
3. Add vehicle eligibility validation
4. Build TRA010 UI screens

Effort: 5-7 days
Risk: MEDIUM
```

---

### 🟢 NICE TO HAVE

#### Priority 9: TRA050 (Week 5)
```
Status: Requirements not defined yet
Action: Request clarification on TRA050 scope
```

---

## Detailed Task Breakdown

### Week 1: Foundation Phase

#### Day 1-2: Backend Setup
- [ ] Create Flask application structure
- [ ] Set up environment variables (GEMINI_API_KEY, MONGODB_URI)
- [ ] Implement MongoDB connection with circuit breaker
- [ ] Create health check endpoint
- [ ] Deploy to test environment

#### Day 3-4: Gemini Integration
- [ ] Integrate Gemini 2.5 Pro API
- [ ] Implement PDF → JSON extraction prompt
- [ ] Test with sample ITV PDFs
- [ ] Validate extraction accuracy (target: >95%)
- [ ] Add error handling and retries

#### Day 5: TRA020 Data Models
- [ ] Create Dart models matching Gemini output
- [ ] Add JSON serialization
- [ ] Create TypeScript types for frontend-backend contract
- [ ] Write model unit tests

---

### Week 2: TRA020 Core Logic

#### Day 1-2: Business Rules BR-001 to BR-004
- [ ] Implement ownership validation (BR-001)
- [ ] Implement renting checks (BR-002, BR-002a, BR-002b)
- [ ] Implement historical ownership (BR-003)
- [ ] Implement post-2023 rule (BR-004)
- [ ] Unit tests for each rule

#### Day 3: Inspection Filtering
- [ ] Implement BR-005 (skip unfavorable results)
- [ ] Implement BR-006 (skip decreasing km)
- [ ] Create inspection filter service
- [ ] Test edge cases

#### Day 4-5: Distance Calculations
- [ ] Implement km ITVs calculation
- [ ] Implement Días entre calculation
- [ ] Implement km 1 año formula
- [ ] Implement km nac (with tachograph integration stub)
- [ ] Integration tests

---

### Week 3: Integration & Output

#### Day 1-2: Frontend-Backend Connection
- [ ] Create HTTP service in Flutter
- [ ] Replace local PDF extraction with API calls
- [ ] Add authentication flow
- [ ] Implement error handling

#### Day 3: Output Table Generation
- [ ] Create TRA020 results table widget
- [ ] Implement Spanish formatting
- [ ] Add comment generation
- [ ] Excel export

#### Day 4-5: Client Master List
- [ ] Create client database
- [ ] Implement ownership matching
- [ ] Add admin interface
- [ ] Test BR-001 with real data

---

### Week 4: TRA010 System

#### Day 1-2: TRA010 Data Models & Calculator
- [ ] Create TRA010 vehicle model
- [ ] Implement economic capacity formulas
- [ ] Add authorization validation

#### Day 3-5: TRA010 UI & Integration
- [ ] Create TRA010 screens
- [ ] Add navigation
- [ ] Integrate with backend
- [ ] End-to-end testing

---

### Week 5: Testing & Polish

#### Day 1-3: Comprehensive Testing
- [ ] Unit tests for all services
- [ ] Integration tests for workflows
- [ ] Performance testing (200+ vehicles)
- [ ] User acceptance testing

#### Day 4-5: Documentation & Deployment
- [ ] Update README with TRA020/TRA010 docs
- [ ] Create user guide
- [ ] Deploy to production
- [ ] Handoff training

---

## Risk Mitigation Strategies

### Risk 1: Gemini API Accuracy <95%
**Mitigation**:
- Implement validation layer after extraction
- Flag low-confidence extractions for manual review
- Maintain feedback loop to improve prompts
- Test with 100+ real ITV PDFs before production

### Risk 2: Complex Business Rules with Edge Cases
**Mitigation**:
- Start with comprehensive unit tests (TDD approach)
- Create test fixtures for all edge cases
- Implement manual override capability
- Add detailed logging for debugging

### Risk 3: Date Handling Errors (01/01/2023 cutoff, 14-month rule)
**Mitigation**:
- Use standardized date library (date-fns or similar)
- Handle all Spanish date formats
- Account for timezone issues
- Test with dates near cutoffs (12/31/2022, 01/02/2023)

### Risk 4: Client Master List Maintenance
**Mitigation**:
- Build admin interface for client management
- Implement fuzzy matching (Levenshtein distance)
- Allow commercial team to flag unrecognized owners
- Quarterly data quality audits

### Risk 5: Performance with 200+ Vehicles
**Mitigation**:
- Implement backend job queue
- Add caching for repeated calculations
- Use database indexes on matricula, fecha
- Monitor and optimize slow queries

---

## Dependencies & Prerequisites

### External Services Required
1. **Gemini API**
   - API Key: `GEMINI_API_KEY` (get from https://makersuite.google.com/app/apikey)
   - Model: `gemini-2.5-pro`
   - Rate limits: Check quotas

2. **MongoDB (Firestore MongoDB API)**
   - Connection: `REDACTED_DB_URI`
   - Database: `cae-express-tra020`
   - Collection: `leads`
   - Note: Must use `retryWrites=false` (Firestore limitation)

3. **Redis** (Optional for caching)
   - Host: `redis-17420.c328.europe-west3-1.gce.cloud.redislabs.com`
   - Port: `17420`
   - Password: `REDACTED_REDIS_CRED`
   - Database: `0`

### Development Environment
- Flutter 3.24+
- Dart 3.9.2+
- Python 3.10+
- Node.js 18+ (for tooling)

### Python Packages
```
flask==latest
flask-cors==latest
pymongo==latest
redis==latest
google-generativeai==latest
```

---

## Success Metrics

### Phase 1 Completion (Week 1)
- ✅ Backend API deployed and accessible
- ✅ Gemini extraction returns 200+ fields
- ✅ MongoDB connection stable
- ✅ /api/extract-pdf processes PDFs in <30s

### Phase 2 Completion (Week 2)
- ✅ All 9 TRA020 business rules implemented
- ✅ Distance calculations match manual Excel
- ✅ Inspection filtering works correctly
- ✅ 95%+ test coverage on core logic

### Phase 3 Completion (Week 3)
- ✅ Frontend calls backend API successfully
- ✅ TRA020 output table matches template exactly
- ✅ Spanish comments generated correctly
- ✅ Excel export opens in Excel

### Phase 4 Completion (Week 4)
- ✅ TRA010 calculator operational
- ✅ Economic capacity formulas correct
- ✅ TRA010 UI integrated

### Phase 5 Completion (Week 5)
- ✅ Process 200+ vehicles in <10 minutes
- ✅ Zero critical bugs in production
- ✅ User acceptance sign-off
- ✅ Documentation complete

---

## Key Decisions Needed

### Decision 1: Backend Deployment Strategy
**Options**:
- A) Deploy to existing Firebase/Cloud Run
- B) Use Heroku/Railway for quick deployment
- C) Deploy to VPS/DigitalOcean droplet

**Recommendation**: Option A (Firebase/Cloud Run) for consistency

---

### Decision 2: Client Master List Data Source
**Options**:
- A) Manual CSV upload by admin
- B) Import from existing CRM/ERP system
- C) Build incrementally from processed leads

**Recommendation**: Start with Option A, migrate to B when available

---

### Decision 3: Tachograph Integration (km int)
**Options**:
- A) Manual input for now (0 default)
- B) API integration with tachograph provider
- C) Upload CSV with matricula → km int mapping

**Recommendation**: Option A for MVP, Option C for next version

---

## Next Actions

### Immediate (This Week)
1. ✅ Review and approve gap analysis PR
2. [ ] Set up development environment
3. [ ] Create backend repository structure
4. [ ] Provision Gemini API key
5. [ ] Test MongoDB connection

### Short Term (Next 2 Weeks)
1. [ ] Implement Phase 1 (Foundation)
2. [ ] Implement Phase 2 (TRA020 Core)
3. [ ] Begin Phase 3 (Integration)

### Medium Term (Weeks 3-5)
1. [ ] Complete integration
2. [ ] Implement TRA010
3. [ ] Testing and deployment

---

## Communication Plan

### Weekly Check-ins
- **Monday**: Review previous week, plan current week
- **Wednesday**: Mid-week progress update
- **Friday**: Demo working features, blockers discussion

### Deliverables
- **Week 1**: Working backend API + Gemini extraction
- **Week 2**: TRA020 business rules + calculations demo
- **Week 3**: End-to-end TRA020 workflow
- **Week 4**: TRA010 demo
- **Week 5**: Production deployment

---

## Conclusion

The gap analysis reveals that while we have a solid UI foundation (30% complete), **the core TRA020/TRA010 business logic is 0% complete**. The implementation requires:

1. **Backend-first approach**: Build Flask API with Gemini integration first
2. **Sequential dependencies**: Can't do calculations without data models, can't do UI without calculations
3. **5-week timeline**: Realistic estimate for full feature parity
4. **High complexity**: 9 interconnected business rules with many edge cases

**Recommended Strategy**: Follow the 5-phase plan sequentially, focusing on TRA020 first (it's the most complex), then TRA010, then TRA050 (when requirements are clarified).

---

**Document Created**: 2025-12-18
**Author**: Claude AI Assistant (GenSpark)
**Pull Request**: https://github.com/travisedwarddayton-ui/mycaeproject/pull/1
**Next Review**: After backend infrastructure setup (Week 1)
