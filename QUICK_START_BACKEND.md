# Quick Start: Backend Development

**Goal**: Build the Flask backend with Gemini PDF extraction for TRA020/TRA010
**Time Estimate**: 1 week (Phase 1)
**Prerequisites**: Python 3.10+, pip, access to MongoDB and Gemini API

---

## 🚀 Getting Started (5 Minutes)

### Step 1: Clone and Setup Environment
```bash
cd /home/user/webapp
cp .env.example .env

# Edit .env and add your Gemini API key:
# GEMINI_API_KEY=your_api_key_here
# (MongoDB and Redis are already configured)
```

### Step 2: Create Backend Directory Structure
```bash
mkdir -p backend/{services,models,routes,tests}
touch backend/__init__.py
touch backend/app.py
touch backend/services/{gemini_extractor,tra020_processor,database}.py
touch backend/models/{vehicle,lead,tra020_result}.py
touch backend/routes/{api,processor}.py
```

### Step 3: Install Dependencies
```bash
cd backend
cat > requirements.txt << 'EOF'
flask==3.0.0
flask-cors==4.0.0
pymongo==4.6.0
redis==5.0.1
google-generativeai==0.3.2
python-dotenv==1.0.0
pdfplumber==0.10.3
PyPDF2==3.0.1
gunicorn==21.2.0
EOF

pip install -r requirements.txt
```

---

## 📁 Backend Architecture

```
backend/
├── app.py                      # Flask application entry point
├── requirements.txt            # Python dependencies
├── .env                        # Environment variables (not in git)
│
├── services/
│   ├── gemini_extractor.py    # Gemini 2.5 Pro PDF extraction
│   ├── tra020_processor.py    # TRA020 business rules engine
│   ├── tra010_processor.py    # TRA010 economic capacity calculator
│   └── database.py             # MongoDB connection manager
│
├── models/
│   ├── vehicle.py              # Vehicle data model (200+ fields)
│   ├── lead.py                 # Lead/submission model
│   └── tra020_result.py        # TRA020 calculation result
│
├── routes/
│   ├── api.py                  # User-facing endpoints
│   └── processor.py            # Grecert processor endpoints
│
└── tests/
    ├── test_gemini.py
    ├── test_tra020.py
    └── test_database.py
```

---

## 🔌 Priority 1: MongoDB Connection (30 mins)

### Create `backend/services/database.py`

```python
import os
from pymongo import MongoClient
from pymongo.errors import ConnectionFailure

class Database:
    def __init__(self):
        self.client = None
        self.db = None
        self.connect()
    
    def connect(self):
        uri = os.environ.get('MONGODB_URI')
        db_name = os.environ.get('MONGODB_DB', 'cae-express-tra020')
        
        self.client = MongoClient(
            uri,
            maxPoolSize=50,
            minPoolSize=5,
            serverSelectionTimeoutMS=2000,
            socketTimeoutMS=1000,
            retryWrites=False  # CRITICAL for Firestore
        )
        
        self.client.admin.command('ping')
        self.db = self.client[db_name]
        print(f"✅ Connected to MongoDB: {db_name}")
    
    def get_leads(self):
        return self.db['leads']
    
    def close(self):
        if self.client:
            self.client.close()

# Singleton instance
db = Database()
```

### Test Connection
```bash
python3 -c "
from services.database import db
print('Testing connection...')
leads = db.get_leads()
print(f'Collection: {leads.name}')
print(f'Document count: {leads.count_documents({})}')
print('✅ Success!')
"
```

---

## 🤖 Priority 2: Gemini PDF Extraction (2-3 days)

### Create `backend/services/gemini_extractor.py`

```python
import os
import google.generativeai as genai
from typing import Dict, Any
import json
import pdfplumber
import base64

class GeminiExtractor:
    def __init__(self):
        api_key = os.environ.get('GEMINI_API_KEY')
        if not api_key:
            raise ValueError("GEMINI_API_KEY not set")
        
        genai.configure(api_key=api_key)
        self.model = genai.GenerativeModel('gemini-2.5-pro')
    
    def extract_itv_data(self, pdf_bytes: bytes) -> Dict[str, Any]:
        """
        Extract all fields from ITV PDF using Gemini 2.5 Pro
        Target: 200+ fields from DGT vehicle report
        """
        
        # Convert PDF to base64 for Gemini
        pdf_b64 = base64.b64encode(pdf_bytes).decode()
        
        # Extraction prompt (from requirements)
        prompt = """
        You are an information extraction engine for Spanish DGT vehicle reports.
        
        Extract ALL fields from this ITV PDF and return as JSON.
        
        Required top-level keys:
        - identificacion_documento
        - vehiculo
        - titular_actual
        - renting_arrendamiento
        - historial_titulares
        - estado_administrativo
        - seguro
        - itv
        - kilometraje
        - combustible_y_emisiones
        - informacion_tecnica
        - rellamadas
        
        CRITICAL:
        - Extract FULL inspection history with fecha, kilometros, resultado
        - Extract ALL ownership changes with dates
        - Extract ALL renting contracts with arrendatario and dates
        - Extract ALL BAJAS records if present
        
        Return ONLY valid JSON, no markdown, no explanations.
        """
        
        # Send to Gemini
        response = self.model.generate_content([
            {'mime_type': 'application/pdf', 'data': pdf_b64},
            prompt
        ])
        
        # Parse JSON response
        text = response.text.strip()
        if text.startswith('```json'):
            text = text[7:]
        if text.endswith('```'):
            text = text[:-3]
        
        data = json.loads(text.strip())
        
        # Validate critical fields
        self._validate_extraction(data)
        
        return data
    
    def _validate_extraction(self, data: Dict[str, Any]):
        """Ensure critical TRA020 fields are present"""
        required = [
            'vehiculo.matricula',
            'itv.historial_inspecciones',
            'titular_actual.nombre'
        ]
        
        for path in required:
            parts = path.split('.')
            obj = data
            for part in parts:
                if part not in obj:
                    raise ValueError(f"Missing required field: {path}")
                obj = obj[part]
```

### Test Gemini Extraction
```python
# backend/tests/test_gemini.py
from services.gemini_extractor import GeminiExtractor

extractor = GeminiExtractor()

with open('sample_itv.pdf', 'rb') as f:
    pdf_bytes = f.read()

data = extractor.extract_itv_data(pdf_bytes)

# Verify key fields
assert 'vehiculo' in data
assert 'matricula' in data['vehiculo']
assert 'itv' in data
assert len(data['itv']['historial_inspecciones']) >= 2

print(f"✅ Extracted {len(data.keys())} top-level sections")
print(f"✅ Matrícula: {data['vehiculo']['matricula']}")
print(f"✅ Inspections: {len(data['itv']['historial_inspecciones'])}")
```

---

## 🔧 Priority 3: Flask API Endpoints (1 day)

### Create `backend/app.py`

```python
import os
from flask import Flask, request, jsonify
from flask_cors import CORS
from dotenv import load_dotenv
from services.database import db
from services.gemini_extractor import GeminiExtractor
from datetime import datetime

load_dotenv()

app = Flask(__name__)
CORS(app, origins=os.environ.get('CORS_ORIGINS', '*').split(','))

extractor = GeminiExtractor()

@app.route('/health')
def health():
    """Health check endpoint"""
    try:
        db.client.admin.command('ping')
        return jsonify({
            "status": "healthy",
            "mongodb": "connected",
            "timestamp": datetime.utcnow().isoformat()
        })
    except Exception as e:
        return jsonify({
            "status": "unhealthy",
            "mongodb": f"disconnected: {str(e)}",
            "timestamp": datetime.utcnow().isoformat()
        }), 500

@app.route('/api/extract-pdf', methods=['POST'])
def extract_pdf():
    """
    Extract vehicle data from ITV PDF using Gemini
    
    Expected: multipart/form-data with 'pdf' file
    Returns: JSON with 200+ DGT fields
    """
    try:
        if 'pdf' not in request.files:
            return jsonify({"error": "No PDF file provided"}), 400
        
        pdf_file = request.files['pdf']
        pdf_bytes = pdf_file.read()
        
        # Extract with Gemini
        vehicle_data = extractor.extract_itv_data(pdf_bytes)
        
        return jsonify({
            "success": True,
            "vehicle_data": vehicle_data,
            "extracted_at": datetime.utcnow().isoformat()
        })
        
    except Exception as e:
        return jsonify({
            "success": False,
            "error": str(e)
        }), 500

@app.route('/api/save-lead', methods=['POST'])
def save_lead():
    """Save extracted vehicle data as a lead"""
    try:
        data = request.json
        
        lead = {
            "email": data.get('email'),
            "name": data.get('name'),
            "auth_method": data.get('auth_method', 'email'),
            "status": "new",
            "created_at": datetime.utcnow(),
            "updated_at": datetime.utcnow(),
            "vehicle_data": data.get('vehicle_data'),
            "caeCalculation": data.get('caeCalculation', {})
        }
        
        result = db.get_leads().insert_one(lead)
        
        return jsonify({
            "success": True,
            "lead_id": str(result.inserted_id)
        })
        
    except Exception as e:
        return jsonify({
            "success": False,
            "error": str(e)
        }), 500

@app.route('/api/processor/all-leads', methods=['GET'])
def get_all_leads():
    """Get all leads for Grecert processor dashboard"""
    try:
        leads = list(db.get_leads().find().sort("created_at", -1))
        
        # Convert ObjectId to string
        for lead in leads:
            lead['id'] = str(lead.pop('_id'))
        
        return jsonify({
            "success": True,
            "count": len(leads),
            "leads": leads,
            "database": "mongodb"
        })
        
    except Exception as e:
        return jsonify({
            "success": False,
            "error": str(e),
            "leads": []
        }), 500

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 5061))
    app.run(host='0.0.0.0', port=port, debug=True)
```

### Run Backend
```bash
cd backend
python app.py

# Output:
# * Running on http://0.0.0.0:5061
# ✅ Connected to MongoDB: cae-express-tra020
```

### Test Endpoints
```bash
# Health check
curl http://localhost:5061/health

# Extract PDF
curl -X POST http://localhost:5061/api/extract-pdf \
  -F "pdf=@sample_itv.pdf"
```

---

## 📊 Priority 4: TRA020 Business Rules (2-3 days)

### Create `backend/services/tra020_processor.py`

```python
from typing import Dict, List, Any
from datetime import datetime, timedelta

class TRA020Processor:
    """
    Implements TRA020 business rules (BR-001 to BR-009)
    """
    
    OWNERSHIP_CUTOFF = datetime(2023, 1, 1)
    MIN_RENTAL_MONTHS = 14
    
    def __init__(self, client_master_list: List[str]):
        """
        client_master_list: List of client NIF/CIF for ownership validation
        """
        self.clients = set(client_master_list)
    
    def process_vehicle(self, vehicle_data: Dict[str, Any]) -> Dict[str, Any]:
        """
        Process vehicle through all TRA020 rules
        Returns: eligibility result + calculated values
        """
        
        # BR-001: Check client ownership
        eligible, reason = self._check_ownership(vehicle_data)
        if not eligible:
            return self._ineligible_result(vehicle_data, reason)
        
        # BR-002: Check renting status
        eligible, reason = self._check_renting(vehicle_data)
        if not eligible:
            return self._ineligible_result(vehicle_data, reason)
        
        # BR-004: Check post-2023 ownership
        bajas = self._check_bajas(vehicle_data)
        
        # BR-005, BR-006: Filter inspections
        valid_inspections = self._filter_inspections(vehicle_data)
        
        if len(valid_inspections) < 2:
            return self._ineligible_result(
                vehicle_data,
                "Insufficient inspection history (<2 valid inspections)"
            )
        
        # BR-007: Calculate distances
        distances = self._calculate_distances(valid_inspections)
        
        # BR-008: National km
        km_nac = self._calculate_national_km(distances, vehicle_data)
        
        return {
            "eligible": True,
            "matricula": vehicle_data['vehiculo']['matricula'],
            "fecha_penultima": distances['fecha_penultima'],
            "lectura_penultima": distances['lectura_penultima'],
            "fecha_ultima": distances['fecha_ultima'],
            "lectura_ultima": distances['lectura_ultima'],
            "dias_entre": distances['dias_entre'],
            "km_itvs": distances['km_itvs'],
            "km_1_anio": distances['km_1_anio'],
            "km_int": distances.get('km_int', 0),
            "km_nac": km_nac,
            "comentarios": bajas if bajas else ""
        }
    
    def _check_ownership(self, data: Dict) -> tuple[bool, str]:
        """BR-001: Client ownership validation"""
        titular = data.get('titular_actual', {})
        nif = titular.get('nif_cif', '')
        
        if nif in self.clients:
            return True, ""
        
        # Check if currently renting
        renting = data.get('renting_arrendamiento', {})
        if renting.get('es_renting') and renting.get('arrendatario', '') in self.clients:
            return True, ""
        
        return False, "El vehículo no es susceptible de generar CAEs"
    
    def _check_renting(self, data: Dict) -> tuple[bool, str]:
        """BR-002: Renting validation with 14-month rule"""
        renting = data.get('renting_arrendamiento', {})
        
        if not renting.get('es_renting'):
            return True, ""  # Not rented, ownership already validated
        
        # Check 14-month requirement
        historial = renting.get('historial_arrendatarios', [])
        for period in historial:
            if period.get('nombre') not in self.clients:
                continue
            
            start = datetime.fromisoformat(period['fecha_inicio'])
            end = period.get('fecha_fin')
            end_date = datetime.fromisoformat(end) if end else datetime.now()
            
            months = (end_date - start).days / 30.44
            if months >= self.MIN_RENTAL_MONTHS:
                return True, ""
        
        return False, f"Renting period < {self.MIN_RENTAL_MONTHS} months"
    
    def _check_bajas(self, data: Dict) -> str:
        """Check for BAJAS after 01/01/2023"""
        bajas = data.get('estado_administrativo', {}).get('bajas', [])
        
        for baja in bajas:
            fecha = datetime.fromisoformat(baja['fecha'])
            if fecha >= self.OWNERSHIP_CUTOFF:
                fecha_str = fecha.strftime('%d/%m/%Y')
                # Assuming baja has end date (may need adjustment)
                return f"Vehículo de baja del {fecha_str} hasta [end date]"
        
        return ""
    
    def _filter_inspections(self, data: Dict) -> List[Dict]:
        """BR-005, BR-006: Filter valid inspections"""
        inspections = data.get('itv', {}).get('historial_inspecciones', [])
        
        # BR-005: Only FAVORABLE
        favorable = [i for i in inspections if i.get('resultado') == 'FAVORABLE']
        
        # Sort by date descending
        favorable.sort(key=lambda x: x['fecha'], reverse=True)
        
        # BR-006: Skip decreasing km
        valid = []
        last_km = None
        
        for inspection in favorable:
            km = inspection.get('kilometros')
            if km is None:
                continue
            
            if last_km is None or km < last_km:
                valid.append(inspection)
                last_km = km
        
        return valid[:2]  # Last 2 valid
    
    def _calculate_distances(self, inspections: List[Dict]) -> Dict:
        """BR-007: Distance calculations"""
        ultima = inspections[0]
        penultima = inspections[1]
        
        km_itvs = ultima['kilometros'] - penultima['kilometros']
        
        fecha_ultima = datetime.fromisoformat(ultima['fecha'])
        fecha_penultima = datetime.fromisoformat(penultima['fecha'])
        dias_entre = (fecha_ultima - fecha_penultima).days
        
        km_1_anio = (km_itvs / dias_entre) * 365
        
        return {
            "fecha_ultima": ultima['fecha'],
            "lectura_ultima": ultima['kilometros'],
            "fecha_penultima": penultima['fecha'],
            "lectura_penultima": penultima['kilometros'],
            "dias_entre": dias_entre,
            "km_itvs": km_itvs,
            "km_1_anio": round(km_1_anio, 2)
        }
    
    def _calculate_national_km(self, distances: Dict, data: Dict) -> float:
        """BR-008: National km = Total - International"""
        km_1_anio = distances['km_1_anio']
        
        # TODO: Integrate with tachograph data (BR-009)
        # For now, assume km_int = 0
        km_int = 0
        
        return km_1_anio - km_int
    
    def _ineligible_result(self, data: Dict, reason: str) -> Dict:
        """Return ineligible result"""
        return {
            "eligible": False,
            "matricula": data['vehiculo']['matricula'],
            "comentarios": reason
        }
```

---

## ✅ Success Criteria (Phase 1)

### Week 1 Deliverables:
- [ ] MongoDB connection working
- [ ] Gemini API extracts 200+ fields
- [ ] `/api/extract-pdf` endpoint returns full DGT schema
- [ ] `/api/save-lead` persists to MongoDB
- [ ] `/health` endpoint reports status
- [ ] Test with 10+ real ITV PDFs
- [ ] Extraction accuracy >95%

### Testing Checklist:
```bash
# 1. Health check
curl http://localhost:5061/health

# 2. Extract PDF
curl -X POST http://localhost:5061/api/extract-pdf -F "pdf=@test.pdf"

# 3. Save lead
curl -X POST http://localhost:5061/api/save-lead \
  -H "Content-Type: application/json" \
  -d '{"email":"test@test.com","vehicle_data":{...}}'

# 4. Get all leads
curl http://localhost:5061/api/processor/all-leads
```

---

## 📚 Next Steps (Week 2)

After Phase 1 is complete:
1. Implement TRA020 business rules endpoint
2. Add distance calculation service
3. Create TRA020 output table generator
4. Build client master list validator
5. Integrate frontend with backend

---

## 🆘 Troubleshooting

### MongoDB Connection Issues
See `MONGODB_SETUP.md` for detailed troubleshooting

### Gemini API Errors
- Check API key is set: `echo $GEMINI_API_KEY`
- Verify quota: https://makersuite.google.com/app/usage
- Check model name: `gemini-2.5-pro` (not `gemini-pro`)

### Port Already in Use
```bash
lsof -ti:5061 | xargs kill -9
python app.py
```

---

**Ready to Start**: All documentation and connection strings are configured!
**Next**: Create `backend/app.py` and start implementing endpoints.
