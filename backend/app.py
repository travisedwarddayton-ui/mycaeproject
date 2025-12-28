"""
CAE Express Backend API
Flask application for TRA020/TRA010 vehicle processing
"""
import os
from flask import Flask, request, jsonify
from flask_cors import CORS
from dotenv import load_dotenv
from datetime import datetime
import traceback

from services.database import get_database
from services.gemini_extractor import get_extractor
from services.tra020_processor import get_processor
from models.tra020_models import TRA020Vehicle

# Load environment variables
load_dotenv()

# Initialize Flask app
app = Flask(__name__)

# Configure CORS - Allow all origins for all routes in development
CORS(app, 
     resources={
         r"/*": {
             "origins": "*",
             "methods": ["GET", "POST", "PUT", "DELETE", "OPTIONS"],
             "allow_headers": ["Content-Type", "Authorization"],
             "expose_headers": ["Content-Type"],
             "supports_credentials": False
         }
     })

# Initialize services
db = get_database()
extractor = get_extractor()

# Initialize TRA020 processor with default client list
# TODO: Load from database in production
DEFAULT_CLIENTS = []
tra020_processor = get_processor(DEFAULT_CLIENTS)

print("🚀 CAE Express Backend API initialized")


@app.route('/health', methods=['GET'])
def health_check():
    """
    Health check endpoint
    Returns database and service status
    """
    try:
        # Test MongoDB connection
        db_status = db.test_connection()
        db_stats = db.get_stats() if db_status else {}
        
        return jsonify({
            "status": "healthy" if db_status else "degraded",
            "timestamp": datetime.utcnow().isoformat(),
            "services": {
                "mongodb": "connected" if db_status else "disconnected",
                "gemini": "configured",
                "database_stats": db_stats
            },
            "version": "1.0.0-phase1"
        }), 200 if db_status else 503
        
    except Exception as e:
        return jsonify({
            "status": "unhealthy",
            "timestamp": datetime.utcnow().isoformat(),
            "error": str(e)
        }), 500


@app.route('/api/extract-pdf', methods=['POST'])
def extract_pdf():
    """
    Extract vehicle data from ITV PDF using Gemini 2.5 Pro
    
    Request: multipart/form-data with 'pdf' file
    Response: JSON with 200+ DGT vehicle fields
    """
    try:
        # Validate file upload
        if 'pdf' not in request.files:
            return jsonify({
                "success": False,
                "error": "No PDF file provided. Use 'pdf' field in multipart/form-data"
            }), 400
        
        pdf_file = request.files['pdf']
        
        if pdf_file.filename == '':
            return jsonify({
                "success": False,
                "error": "Empty filename"
            }), 400
        
        # Read PDF bytes
        pdf_bytes = pdf_file.read()
        
        if len(pdf_bytes) == 0:
            return jsonify({
                "success": False,
                "error": "Empty PDF file"
            }), 400
        
        print(f"📄 Processing PDF: {pdf_file.filename} ({len(pdf_bytes)} bytes)")
        
        # Extract with Gemini
        vehicle_data = extractor.extract_itv_data(pdf_bytes, pdf_file.filename)
        
        return jsonify({
            "success": True,
            "vehicle_data": vehicle_data,
            "metadata": {
                "filename": pdf_file.filename,
                "file_size_bytes": len(pdf_bytes),
                "extracted_at": datetime.utcnow().isoformat(),
                "extractor": "gemini-2.5-pro"
            }
        }), 200
        
    except ValueError as e:
        return jsonify({
            "success": False,
            "error": f"Extraction validation failed: {str(e)}"
        }), 422
        
    except Exception as e:
        print(f"❌ PDF extraction failed: {e}")
        traceback.print_exc()
        return jsonify({
            "success": False,
            "error": f"Extraction failed: {str(e)}"
        }), 500


@app.route('/api/save-lead', methods=['POST'])
def save_lead():
    """
    Save extracted vehicle data as a lead in MongoDB
    
    Request body:
    {
      "email": "user@example.com",
      "name": "User Name",
      "auth_method": "google" | "email",
      "vehicle_data": { ... extracted data ... },
      "caeCalculation": { ... optional CAE calculation ... }
    }
    """
    try:
        data = request.json
        
        if not data:
            return jsonify({
                "success": False,
                "error": "No JSON data provided"
            }), 400
        
        # Validate required fields
        if 'email' not in data:
            return jsonify({
                "success": False,
                "error": "Missing required field: email"
            }), 400
        
        if 'vehicle_data' not in data:
            return jsonify({
                "success": False,
                "error": "Missing required field: vehicle_data"
            }), 400
        
        # Create lead document
        lead = {
            "email": data.get('email'),
            "name": data.get('name', ''),
            "auth_method": data.get('auth_method', 'email'),
            "status": data.get('status', 'new'),
            "created_at": datetime.utcnow(),
            "updated_at": datetime.utcnow(),
            "vehicle_data": data.get('vehicle_data'),
            "caeCalculation": data.get('caeCalculation', {})
        }
        
        # Insert into MongoDB
        leads_collection = db.get_leads_collection()
        result = leads_collection.insert_one(lead)
        
        print(f"✅ Saved lead: {result.inserted_id} for {data.get('email')}")
        
        return jsonify({
            "success": True,
            "lead_id": str(result.inserted_id),
            "created_at": lead['created_at'].isoformat()
        }), 201
        
    except Exception as e:
        print(f"❌ Save lead failed: {e}")
        traceback.print_exc()
        return jsonify({
            "success": False,
            "error": f"Failed to save lead: {str(e)}"
        }), 500


@app.route('/api/leads', methods=['GET'])
def get_user_leads():
    """
    Get leads for a specific user (filtered by email)
    
    Query params: ?email=user@example.com
    """
    try:
        email = request.args.get('email')
        
        if not email:
            return jsonify({
                "success": False,
                "error": "Missing required query parameter: email"
            }), 400
        
        # Query leads
        leads_collection = db.get_leads_collection()
        leads = list(leads_collection.find({"email": email}).sort("created_at", -1))
        
        # Convert ObjectId to string
        for lead in leads:
            lead['id'] = str(lead.pop('_id'))
            # Convert datetime to ISO string
            if 'created_at' in lead:
                lead['created_at'] = lead['created_at'].isoformat()
            if 'updated_at' in lead:
                lead['updated_at'] = lead['updated_at'].isoformat()
        
        return jsonify({
            "success": True,
            "count": len(leads),
            "email": email,
            "leads": leads
        }), 200
        
    except Exception as e:
        print(f"❌ Get user leads failed: {e}")
        traceback.print_exc()
        return jsonify({
            "success": False,
            "error": str(e),
            "leads": []
        }), 500


@app.route('/api/processor/all-leads', methods=['GET'])
def get_all_leads():
    """
    Get ALL leads for Grecert processor dashboard
    No filtering - returns all leads in database
    """
    try:
        leads_collection = db.get_leads_collection()
        leads = list(leads_collection.find().sort("created_at", -1))
        
        # Convert ObjectId to string and datetime to ISO
        for lead in leads:
            lead['id'] = str(lead.pop('_id'))
            if 'created_at' in lead:
                lead['created_at'] = lead['created_at'].isoformat()
            if 'updated_at' in lead:
                lead['updated_at'] = lead['updated_at'].isoformat()
        
        print(f"📊 Processor: Retrieved {len(leads)} total leads")
        
        return jsonify({
            "success": True,
            "count": len(leads),
            "leads": leads,
            "database": "mongodb"
        }), 200
        
    except Exception as e:
        print(f"❌ Get all leads failed: {e}")
        traceback.print_exc()
        return jsonify({
            "success": False,
            "error": str(e),
            "leads": []
        }), 500


@app.route('/api/upload', methods=['POST'])
def upload_and_save():
    """
    Combined endpoint: Extract PDF + Save lead in one call
    
    Request: multipart/form-data with:
    - pdf: PDF file
    - email: user email
    - name: user name (optional)
    - auth_method: google | email (optional)
    """
    try:
        # Extract PDF
        if 'pdf' not in request.files:
            return jsonify({
                "success": False,
                "error": "No PDF file provided"
            }), 400
        
        pdf_file = request.files['pdf']
        pdf_bytes = pdf_file.read()
        
        # Get user info from form
        email = request.form.get('email')
        if not email:
            return jsonify({
                "success": False,
                "error": "Missing required field: email"
            }), 400
        
        name = request.form.get('name', '')
        auth_method = request.form.get('auth_method', 'email')
        
        # Extract vehicle data
        print(f"📄 Extracting and saving PDF for {email}")
        vehicle_data = extractor.extract_itv_data(pdf_bytes, pdf_file.filename)
        
        # Create and save lead
        lead = {
            "email": email,
            "name": name,
            "auth_method": auth_method,
            "status": "new",
            "created_at": datetime.utcnow(),
            "updated_at": datetime.utcnow(),
            "vehicle_data": vehicle_data,
            "caeCalculation": {}  # Will be calculated by TRA020 processor
        }
        
        leads_collection = db.get_leads_collection()
        result = leads_collection.insert_one(lead)
        
        print(f"✅ Extracted and saved lead: {result.inserted_id}")
        
        return jsonify({
            "success": True,
            "lead_id": str(result.inserted_id),
            "vehicle_data": vehicle_data,
            "metadata": {
                "filename": pdf_file.filename,
                "extracted_at": datetime.utcnow().isoformat()
            }
        }), 201
        
    except Exception as e:
        print(f"❌ Upload and save failed: {e}")
        traceback.print_exc()
        return jsonify({
            "success": False,
            "error": str(e)
        }), 500


@app.route('/api/tra020/process', methods=['POST'])
def tra020_process():
    """
    Process vehicle through TRA020 business rules
    
    Request body:
    {
      "vehicle_data": { ... full Gemini-extracted data ... },
      "client_list": ["NIF1", "NIF2", ...],  // optional, updates processor
      "km_int": 0  // optional, international km from tachograph
    }
    
    Or:
    {
      "vehicle_data": { ... },
      "client_nif": "B12345678"  // single client to add to list
    }
    
    Response:
    {
      "success": true,
      "result": {
        "Matrícula": "1234ABC",
        "Fecha penúlti": "15/03/2024",
        "Lectura k": 125000,
        ... (11-column TRA020 format)
      }
    }
    """
    try:
        data = request.json
        
        if not data or 'vehicle_data' not in data:
            return jsonify({
                "success": False,
                "error": "Missing required field: vehicle_data"
            }), 400
        
        # Update client list if provided
        global tra020_processor
        if 'client_list' in data:
            tra020_processor = get_processor(data['client_list'])
        elif 'client_nif' in data:
            # Add single client to list
            current_clients = list(tra020_processor.clients)
            current_clients.append(data['client_nif'])
            tra020_processor = get_processor(current_clients)
        
        # Create TRA020Vehicle from Gemini data
        vehicle = TRA020Vehicle.from_gemini_data(data['vehicle_data'])
        
        # Set international km if provided
        if 'km_int' in data:
            vehicle.tra020_km_int = data['km_int']
        
        # Process through TRA020 rules
        result = tra020_processor.process_vehicle(vehicle)
        
        # Convert to dict for JSON response
        result_dict = result.to_dict()
        
        return jsonify({
            "success": True,
            "eligible": result.comentarios == "",
            "result": result_dict
        }), 200
        
    except Exception as e:
        print(f"❌ TRA020 processing failed: {e}")
        traceback.print_exc()
        return jsonify({
            "success": False,
            "error": f"TRA020 processing failed: {str(e)}"
        }), 500


@app.route('/api/tra020/batch', methods=['POST'])
def tra020_batch():
    """
    Process multiple vehicles through TRA020
    
    Request body:
    {
      "vehicles": [
        { "vehicle_data": {...}, "km_int": 0 },
        { "vehicle_data": {...}, "km_int": 0 }
      ],
      "client_list": ["NIF1", "NIF2", ...]  // optional
    }
    
    Response:
    {
      "success": true,
      "count": 10,
      "eligible_count": 8,
      "results": [ {...}, {...}, ... ]
    }
    """
    try:
        data = request.json
        
        if not data or 'vehicles' not in data:
            return jsonify({
                "success": False,
                "error": "Missing required field: vehicles"
            }), 400
        
        # Update client list if provided
        global tra020_processor
        if 'client_list' in data:
            tra020_processor = get_processor(data['client_list'])
        
        # Create TRA020Vehicle instances
        vehicles = []
        for v_data in data['vehicles']:
            vehicle = TRA020Vehicle.from_gemini_data(v_data['vehicle_data'])
            if 'km_int' in v_data:
                vehicle.tra020_km_int = v_data['km_int']
            vehicles.append(vehicle)
        
        # Process batch
        results = tra020_processor.process_batch(vehicles)
        
        # Convert to dicts
        results_dicts = [r.to_dict() for r in results]
        eligible_count = sum(1 for r in results if r.comentarios == "")
        
        return jsonify({
            "success": True,
            "count": len(results),
            "eligible_count": eligible_count,
            "results": results_dicts
        }), 200
        
    except Exception as e:
        print(f"❌ TRA020 batch processing failed: {e}")
        traceback.print_exc()
        return jsonify({
            "success": False,
            "error": f"TRA020 batch processing failed: {str(e)}"
        }), 500


@app.errorhandler(404)
def not_found(error):
    """Handle 404 errors"""
    return jsonify({
        "success": False,
        "error": "Endpoint not found",
        "available_endpoints": [
            "GET /health",
            "POST /api/extract-pdf",
            "POST /api/save-lead",
            "GET /api/leads?email=...",
            "GET /api/processor/all-leads",
            "POST /api/upload",
            "POST /api/tra020/process",
            "POST /api/tra020/batch"
        ]
    }), 404


@app.errorhandler(500)
def internal_error(error):
    """Handle 500 errors"""
    return jsonify({
        "success": False,
        "error": "Internal server error"
    }), 500


if __name__ == '__main__':
    port = int(os.environ.get('PORT', 5061))
    debug = os.environ.get('FLASK_DEBUG', 'True').lower() == 'true'
    
    print(f"🚀 Starting CAE Express Backend on port {port}")
    print(f"📊 Debug mode: {debug}")
    print(f"🔗 MongoDB: {db.db_name}")
    print(f"🤖 Gemini: configured")
    print(f"🚛 TRA020: {len(tra020_processor.matcher.raw_clients)} clients")
    print("")
    print("Available endpoints:")
    print("  GET  /health")
    print("  POST /api/extract-pdf")
    print("  POST /api/save-lead")
    print("  GET  /api/leads?email=...")
    print("  GET  /api/processor/all-leads")
    print("  POST /api/upload")
    print("  POST /api/tra020/process")
    print("  POST /api/tra020/batch")
    print("")
    
    app.run(host='0.0.0.0', port=port, debug=debug)
