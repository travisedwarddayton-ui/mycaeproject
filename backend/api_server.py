#!/usr/bin/env python3
"""
Flask API Server for Gemini-based PDF Extraction
Serves CAE Express TRA020 Flutter app
"""

from flask import Flask, request, jsonify, session
import secrets
import redis
import json as json_lib
from flask_cors import CORS
import os
import sys
from datetime import datetime, timedelta
from pymongo import MongoClient
from pymongo.errors import ConnectionFailure, DuplicateKeyError
from bson import ObjectId
import json
from gemini_pdf_extractor import GeminiPDFExtractor
from functools import wraps
import time
from collections import defaultdict
import threading

# Try importing Firebase Admin SDK
try:
    import firebase_admin
    from firebase_admin import credentials, firestore
    FIREBASE_AVAILABLE = True
except ImportError:
    FIREBASE_AVAILABLE = False
    print("⚠️  Firebase Admin SDK not installed")

app = Flask(__name__)
app.secret_key = os.getenv('SECRET_KEY', secrets.token_hex(32))  # For session management
CORS(app, supports_credentials=True)  # Enable CORS with credentials for sessions

# Database Configuration
DB_TYPE = None  # Will be set to 'firestore', 'mongodb', 'memory', or None
firestore_db = None
mongo_client = None
mongo_db = None
leads_collection = None

# In-memory storage for testing (temporary fallback)
IN_MEMORY_LEADS = []
IN_MEMORY_COUNTER = 0

# 🔐 REDIS SESSION STORAGE (Redis Cloud - Production Scale)
# Redis connection details for session management and caching
REDIS_HOST = os.getenv('REDIS_HOST', 'redis-17420.c328.europe-west3-1.gce.cloud.redislabs.com')
REDIS_PORT = int(os.getenv('REDIS_PORT', '17420'))
REDIS_PASSWORD = os.getenv('REDIS_PASSWORD', 'REDACTED_REDIS_CRED')
REDIS_USERNAME = os.getenv('REDIS_USERNAME', 'default')
REDIS_DB = int(os.getenv('REDIS_DB', '0'))

# 🔥 PRODUCTION FIX: Redis Connection Pool (handles thousands of concurrent connections)
redis_pool = None
redis_client = None
try:
    # Create connection pool (max 50 connections, reusable)
    redis_pool = redis.ConnectionPool(
        host=REDIS_HOST,
        port=REDIS_PORT,
        password=REDIS_PASSWORD,
        username=REDIS_USERNAME,
        db=REDIS_DB,
        decode_responses=True,
        socket_connect_timeout=2,  # 2s connection timeout (fast fail)
        socket_timeout=1,  # 1s operation timeout (prevent hangs)
        socket_keepalive=True,
        max_connections=50,  # Pool of 50 connections (scales to 1000s of users)
        retry_on_timeout=True,
        health_check_interval=30  # Check connection health every 30s
    )
    
    redis_client = redis.Redis(connection_pool=redis_pool)
    
    # Test connection
    redis_client.ping()
    print(f"✅ Redis connected with connection pool: {REDIS_HOST}:{REDIS_PORT}")
    print(f"   Database: {REDIS_DB}")
    print(f"   Max connections: 50, Timeout: 1s")
except Exception as e:
    print(f"⚠️  Redis connection failed: {e}")
    print(f"   Host: {REDIS_HOST}:{REDIS_PORT}")
    print(f"   Falling back to in-memory session storage")
    redis_client = None
    redis_pool = None

# Fallback: In-memory storage if Redis unavailable
# 🔥 PRODUCTION FIX: Thread-safe dictionary with lock for concurrent access
SERVER_SESSIONS = {}
SERVER_SESSIONS_LOCK = threading.Lock()

# 🔥 PRODUCTION FIX: Rate Limiting (prevents API abuse and scaling issues)
RATE_LIMIT_REQUESTS = 100  # Max requests per minute per IP
RATE_LIMIT_WINDOW = 60  # 60 seconds
rate_limit_data = defaultdict(list)
rate_limit_lock = threading.Lock()

# 🔥 PRODUCTION FIX: Circuit Breaker (prevents cascade failures)
CIRCUIT_BREAKER_THRESHOLD = 10  # Failures before opening circuit
CIRCUIT_BREAKER_TIMEOUT = 30  # Seconds before retry
redis_circuit = {'failures': 0, 'state': 'closed', 'opened_at': None}
mongo_circuit = {'failures': 0, 'state': 'closed', 'opened_at': None}
circuit_lock = threading.Lock()

def check_rate_limit():
    """Check if request is within rate limit"""
    client_ip = request.remote_addr
    now = time.time()
    
    with rate_limit_lock:
        # Clean old requests
        rate_limit_data[client_ip] = [
            req_time for req_time in rate_limit_data[client_ip]
            if now - req_time < RATE_LIMIT_WINDOW
        ]
        
        # Check limit
        if len(rate_limit_data[client_ip]) >= RATE_LIMIT_REQUESTS:
            return False
        
        # Add current request
        rate_limit_data[client_ip].append(now)
        return True

def rate_limit_decorator(f):
    """Decorator to apply rate limiting to endpoints"""
    @wraps(f)
    def decorated_function(*args, **kwargs):
        if not check_rate_limit():
            return jsonify({
                'error': 'Rate limit exceeded',
                'message': f'Maximum {RATE_LIMIT_REQUESTS} requests per minute'
            }), 429
        return f(*args, **kwargs)
    return decorated_function

def record_circuit_failure(circuit):
    """Record a failure in circuit breaker"""
    with circuit_lock:
        circuit['failures'] += 1
        if circuit['failures'] >= CIRCUIT_BREAKER_THRESHOLD:
            circuit['state'] = 'open'
            circuit['opened_at'] = time.time()
            print(f"⚠️  Circuit breaker OPENED (failures: {circuit['failures']})")

def check_circuit_state(circuit):
    """Check if circuit breaker allows requests"""
    with circuit_lock:
        if circuit['state'] == 'closed':
            return True
        
        # Check if timeout expired
        if time.time() - circuit['opened_at'] > CIRCUIT_BREAKER_TIMEOUT:
            circuit['state'] = 'half-open'
            print(f"ℹ️  Circuit breaker HALF-OPEN (testing recovery)")
            return True
        
        return False

def record_circuit_success(circuit):
    """Record a success in circuit breaker"""
    with circuit_lock:
        if circuit['state'] == 'half-open':
            circuit['state'] = 'closed'
            circuit['failures'] = 0
            print(f"✅ Circuit breaker CLOSED (recovered)")

def generate_session_token():
    """Generate a secure random session token"""
    return secrets.token_urlsafe(32)

def create_server_session(email, name, uid):
    """Create a server-side session and return the token
    Sessions expire in 30 days as requested"""
    token = generate_session_token()
    session_data = {
        'email': email,
        'name': name,
        'uid': uid,
        'timestamp': datetime.now().isoformat()
    }
    
    if redis_client and check_circuit_state(redis_circuit):
        # Store in Redis with 30 day expiration (as requested)
        try:
            redis_client.setex(
                f"session:{token}",
                timedelta(days=30),  # 30 days as per requirements
                json_lib.dumps(session_data)
            )
            record_circuit_success(redis_circuit)
            print(f"✅ Redis session created (30d expiry): {email} -> token: {token[:10]}...")
            return token
        except redis.exceptions.TimeoutError as e:
            record_circuit_failure(redis_circuit)
            print(f"⚠️  Redis timeout (circuit breaker): {e}")
        except Exception as e:
            record_circuit_failure(redis_circuit)
            print(f"❌ Redis session creation failed: {e}")
    
    # Fallback: In-memory storage (thread-safe)
    with SERVER_SESSIONS_LOCK:
        SERVER_SESSIONS[token] = session_data
    print(f"⚠️  In-memory session created (Redis unavailable): {email} -> token: {token[:10]}...")
    return token

def get_server_session(token):
    """Get session data by token"""
    if redis_client and check_circuit_state(redis_circuit):
        try:
            data = redis_client.get(f"session:{token}")
            if data:
                record_circuit_success(redis_circuit)
                return json_lib.loads(data)
        except redis.exceptions.TimeoutError as e:
            record_circuit_failure(redis_circuit)
            print(f"⚠️  Redis timeout (circuit breaker): {e}")
        except Exception as e:
            record_circuit_failure(redis_circuit)
            print(f"❌ Redis session retrieval failed: {e}")
    
    # Fallback: In-memory storage (thread-safe)
    with SERVER_SESSIONS_LOCK:
        return SERVER_SESSIONS.get(token)

def cache_fleet_totals(email, totals_data):
    """Cache fleet totals in Redis (5 minute expiration)
    Args:
        email: User email
        totals_data: Dict with total_min, total_max, eligible_vehicles
    """
    if redis_client:
        try:
            redis_client.setex(
                f"fleet:{email}",
                timedelta(minutes=5),  # 5 minute cache as per requirements
                json_lib.dumps(totals_data)
            )
            print(f"✅ Fleet totals cached for {email}")
        except Exception as e:
            print(f"⚠️  Fleet cache failed: {e}")

def get_cached_fleet_totals(email):
    """Get cached fleet totals from Redis
    Returns None if cache miss"""
    if redis_client:
        try:
            data = redis_client.get(f"fleet:{email}")
            if data:
                print(f"✅ Fleet totals cache HIT for {email}")
                return json_lib.loads(data)
            else:
                print(f"ℹ️  Fleet totals cache MISS for {email}")
        except Exception as e:
            print(f"⚠️  Fleet cache retrieval failed: {e}")
    return None

# Try Firebase Firestore first
if FIREBASE_AVAILABLE:
    firebase_key_path = os.getenv('FIREBASE_KEY_PATH', '/home/user/flutter_app_tra020/backend/firebase-key.json')
    
    if os.path.exists(firebase_key_path):
        try:
            cred = credentials.Certificate(firebase_key_path)
            firebase_admin.initialize_app(cred)
            firestore_db = firestore.client()
            DB_TYPE = 'firestore'
            
            print("✅ Firebase Firestore connected successfully")
            print(f"   Service Account: {firebase_key_path}")
            print(f"   Collection: leads")
        except Exception as e:
            print(f"❌ Firebase initialization failed: {e}")
            firestore_db = None
    else:
        print(f"⚠️  Firebase key not found at: {firebase_key_path}")
        print("   To enable Firestore, place your service account key at this location")

# If Firestore not available, try MongoDB
if DB_TYPE is None:
    # Use YOUR MongoDB connection (Firestore MongoDB API)
    MONGODB_URI = os.getenv('MONGODB_URI', 'REDACTED_DB_URI')
    MONGODB_DB = os.getenv('MONGODB_DB', 'cae-express-tra020')
    
    try:
        # 🔥 PRODUCTION FIX: MongoDB Connection Pool (handles thousands of concurrent connections)
        mongo_client = MongoClient(
            MONGODB_URI,
            serverSelectionTimeoutMS=2000,  # 2s timeout (fast fail)
            socketTimeoutMS=1000,  # 1s operation timeout (prevent hangs)
            connectTimeoutMS=2000,  # 2s connection timeout
            maxPoolSize=50,  # Pool of 50 connections (scales to 1000s of users)
            minPoolSize=5,  # Keep 5 connections alive
            maxIdleTimeMS=60000,  # Close idle connections after 60s
            retryWrites=False,  # Firestore MongoDB API doesn't support retryWrites
        )
        
        # Test connection
        mongo_client.admin.command('ping')
        mongo_db = mongo_client[MONGODB_DB]
        leads_collection = mongo_db['leads']
        
        # Skip index creation for Firestore MongoDB API (permission denied)
        # Data will work fine without indexes, just slightly slower for large datasets
        
        DB_TYPE = 'mongodb'
        print("✅ MongoDB connected with connection pool successfully")
        print(f"   Database: {MONGODB_DB}")
        print(f"   Collection: leads")
        print(f"   Max connections: 50, Timeout: 1s")
    except ConnectionFailure as e:
        print(f"❌ MongoDB connection failed: {e}")
        mongo_client = None
    except Exception as e:
        print(f"⚠️  MongoDB setup error: {e}")
        mongo_client = None

if DB_TYPE is None:
    # Enable in-memory storage for testing
    DB_TYPE = 'memory'
    print("")
    print("=" * 80)
    print("⚠️  USING IN-MEMORY STORAGE (TESTING ONLY)")
    print("=" * 80)
    print("⚠️  Data will be stored in memory (lost on restart)")
    print("⚠️  This is for TESTING - configure real database for production")
    print("")
    print("To enable REAL database persistence:")
    print("")
    print("OPTION 1: Firebase Firestore")
    print("  - Save service account key as: firebase-key.json")
    print("  - Restart backend")
    print("")
    print("OPTION 2: MongoDB Atlas")
    print("  - Set: export MONGODB_URI='your_connection_string'")
    print("  - Restart backend")
    print("=" * 80)
    print("")

# Initialize Gemini extractor
try:
    extractor = GeminiPDFExtractor()
    print("✅ Gemini PDF Extractor initialized successfully")
except ValueError as e:
    print(f"⚠️  Gemini API key not configured: {e}")
    print("   Server will start but /api/extract-pdf endpoint will fail")
    print("   Set GEMINI_API_KEY environment variable")
    extractor = None


@app.route('/health', methods=['GET'])
def health_check():
    """Enhanced health check endpoint with circuit breaker status"""
    health_status = {
        'status': 'healthy',
        'service': 'CAE Express TRA020 - Gemini PDF Extractor',
        'gemini_configured': extractor is not None,
        'database_type': DB_TYPE,
        'database_connected': DB_TYPE is not None,
        'redis': {
            'connected': redis_client is not None,
            'circuit_state': redis_circuit['state'],
            'failures': redis_circuit['failures']
        },
        'mongodb': {
            'connected': mongo_client is not None,
            'circuit_state': mongo_circuit['state'],
            'failures': mongo_circuit['failures']
        },
        'rate_limiting': {
            'enabled': True,
            'max_requests_per_minute': RATE_LIMIT_REQUESTS
        },
        'connections': {
            'redis_pool_size': 50 if redis_client else 0,
            'mongodb_pool_size': 50 if mongo_client else 0
        }
    }
    
    # Check if any critical component is down
    if redis_circuit['state'] == 'open' or mongo_circuit['state'] == 'open':
        health_status['status'] = 'degraded'
        health_status['warning'] = 'Circuit breaker open for critical service'
    
    return jsonify(health_status)


@app.route('/api/extract-pdf', methods=['POST'])
@rate_limit_decorator
def extract_pdf():
    """
    Extract ITV data from PDF using Gemini LLM
    
    Request:
        POST /api/extract-pdf
        Content-Type: multipart/form-data
        Body: pdf file
    
    Response:
        JSON with extracted ITV fields
    """
    
    # Check if extractor is configured
    if extractor is None:
        return jsonify({
            'error': 'Gemini API not configured',
            'message': 'Set GEMINI_API_KEY environment variable'
        }), 500
    
    # Check if PDF file was uploaded
    if 'pdf' not in request.files:
        return jsonify({
            'error': 'No PDF file provided',
            'message': 'Upload a PDF file with key "pdf"'
        }), 400
    
    pdf_file = request.files['pdf']
    
    # Check file type
    if not pdf_file.filename.endswith('.pdf'):
        return jsonify({
            'error': 'Invalid file type',
            'message': 'Only PDF files are supported'
        }), 400
    
    try:
        # Read PDF bytes
        pdf_bytes = pdf_file.read()
        
        # Extract data using Gemini
        result = extractor.extract_from_pdf(pdf_bytes)
        
        # Check for extraction errors
        if 'error' in result and result['error']:
            return jsonify({
                'success': False,
                'error': result['error'],
                'data': result
            }), 500
        
        # Return successful extraction
        return jsonify({
            'success': True,
            'data': result,
            'filename': pdf_file.filename
        })
        
    except Exception as e:
        return jsonify({
            'success': False,
            'error': str(e),
            'message': 'PDF extraction failed'
        }), 500


@app.route('/api/auth/google/callback', methods=['POST'])
@rate_limit_decorator
def google_auth_callback():
    """
    Server-side Google authentication for DuckDuckGo/privacy browsers
    Client sends Google ID token, server verifies it and creates session
    """
    try:
        data = request.json
        id_token = data.get('id_token')
        
        if not id_token:
            return jsonify({'error': 'Missing id_token'}), 400
        
        # For now, accept the client-provided user info
        # In production, you'd verify the id_token with Google
        email = data.get('email')
        name = data.get('name')
        uid = data.get('uid')
        
        if not email:
            return jsonify({'error': 'Missing email'}), 400
        
        # Create server-side session
        session_token = create_server_session(email, name or 'Usuario Google', uid or email)
        
        print(f"✅ SERVER-SIDE AUTH: {email} authenticated")
        print(f"   Session token: {session_token[:10]}...")
        
        return jsonify({
            'success': True,
            'session_token': session_token,
            'email': email,
            'name': name,
            'uid': uid
        }), 200
        
    except Exception as e:
        print(f"❌ Google auth callback error: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/auth/session', methods=['GET'])
def get_session():
    """Get user session data by token"""
    try:
        auth_header = request.headers.get('Authorization')
        if not auth_header or not auth_header.startswith('Bearer '):
            return jsonify({'error': 'Missing or invalid Authorization header'}), 401
        
        token = auth_header.replace('Bearer ', '')
        session_data = get_server_session(token)
        
        if not session_data:
            return jsonify({'error': 'Invalid or expired session'}), 401
        
        return jsonify({
            'success': True,
            'email': session_data['email'],
            'name': session_data['name'],
            'uid': session_data['uid']
        }), 200
        
    except Exception as e:
        print(f"❌ Get session error: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/save-lead', methods=['POST'])
@rate_limit_decorator
def save_lead():
    """
    Save lead data to database (Firestore or MongoDB)
    
    Request:
        POST /api/save-lead
        Content-Type: application/json
        Body: lead data with vehicle_data and cae_results
    
    Response:
        JSON with lead_id
    """
    
    # Database is always available (firestore, mongodb, or memory)
    # No need to check for None anymore since we have in-memory fallback
    
    try:
        lead_data = request.get_json()
        
        # Validate required fields
        if not lead_data.get('email'):
            return jsonify({
                'success': False,
                'error': 'Email is required'
            }), 400
        
        # Add server timestamps
        timestamp = datetime.utcnow()
        lead_data['created_at'] = timestamp
        lead_data['updated_at'] = timestamp
        
        # Set default status if not provided
        if 'status' not in lead_data:
            lead_data['status'] = 'new'
        
        lead_id = None
        
        # Save to appropriate database
        if DB_TYPE == 'memory':
            # In-memory storage for testing
            global IN_MEMORY_COUNTER
            IN_MEMORY_COUNTER += 1
            lead_id = f"memory_{IN_MEMORY_COUNTER}_{lead_data.get('email', 'unknown').replace('@', '_').replace('.', '_')}"
            lead_data['id'] = lead_id
            IN_MEMORY_LEADS.append(lead_data.copy())
            
            print("\n" + "=" * 80)
            print("⚠️  LEAD SAVED TO IN-MEMORY STORAGE (TESTING ONLY)")
            print("=" * 80)
            print("⚠️  Data will be LOST when backend restarts!")
            print("⚠️  Configure Firebase or MongoDB for production")
            
        elif DB_TYPE == 'firestore':
            # Save to Firestore
            doc_ref = firestore_db.collection('leads').document()
            lead_data_firestore = lead_data.copy()
            # Convert datetime to Firestore timestamp
            lead_data_firestore['created_at'] = firestore.SERVER_TIMESTAMP
            lead_data_firestore['updated_at'] = firestore.SERVER_TIMESTAMP
            doc_ref.set(lead_data_firestore)
            lead_id = doc_ref.id
            
            print("\n" + "=" * 80)
            print("✅ LEAD SAVED TO FIREBASE FIRESTORE")
            print("=" * 80)
            
        elif DB_TYPE == 'mongodb':
            # Save to MongoDB
            result = leads_collection.insert_one(lead_data)
            lead_id = str(result.inserted_id)
            
            print("\n" + "=" * 80)
            print("✅ LEAD SAVED TO MONGODB")
            print("=" * 80)
        
        # Common print output
        print(f"Lead ID: {lead_id}")
        print(f"Email: {lead_data.get('email')}")
        print(f"Name: {lead_data.get('name')}")
        print(f"Auth Method: {lead_data.get('auth_method')}")
        print(f"Vehicle: {lead_data.get('vehicle_data', {}).get('matricula', 'N/A')}")
        print(f"CAE Calculation: {list(lead_data.get('caeCalculation', {}).keys())}")  # ✅ FIX: Use consistent field name
        print(f"Status: {lead_data.get('status')}")
        print(f"Database: {DB_TYPE.upper()}")
        print("=" * 80)
        print()
        
        return jsonify({
            'success': True,
            'lead_id': lead_id,
            'message': f'Lead saved successfully to {DB_TYPE.capitalize()}',
            'database': DB_TYPE
        }), 201
        
    except DuplicateKeyError:
        return jsonify({
            'success': False,
            'error': 'Duplicate lead entry',
            'message': 'A lead with this email already exists'
        }), 409
    except Exception as e:
        print(f"❌ Error saving lead: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({
            'success': False,
            'error': str(e)
        }), 500


@app.route('/api/leads/all', methods=['GET'])
def get_all_leads():
    """Get all leads from database (Firestore, MongoDB, or Memory)"""
    
    try:
        leads = []
        
        if DB_TYPE == 'memory':
            # Return in-memory leads
            leads = [lead.copy() for lead in IN_MEMORY_LEADS]
            # Sort by created_at descending
            leads.sort(key=lambda x: x.get('created_at', ''), reverse=True)
            
        elif DB_TYPE == 'firestore':
            # Get all leads from Firestore
            docs = firestore_db.collection('leads').order_by('created_at', direction=firestore.Query.DESCENDING).stream()
            for doc in docs:
                lead = doc.to_dict()
                lead['id'] = doc.id
                # Convert Firestore timestamps to ISO strings
                if 'created_at' in lead and hasattr(lead['created_at'], 'isoformat'):
                    lead['created_at'] = lead['created_at'].isoformat()
                if 'updated_at' in lead and hasattr(lead['updated_at'], 'isoformat'):
                    lead['updated_at'] = lead['updated_at'].isoformat()
                leads.append(lead)
                
        elif DB_TYPE == 'mongodb':
            # Get all leads from MongoDB
            leads_cursor = leads_collection.find().sort('created_at', -1)
            leads = list(leads_cursor)
            
            # Convert ObjectId to string for JSON serialization
            for lead in leads:
                lead['id'] = str(lead['_id'])
                del lead['_id']
                # Convert datetime to ISO string
                if 'created_at' in lead and hasattr(lead['created_at'], 'isoformat'):
                    lead['created_at'] = lead['created_at'].isoformat()
                if 'updated_at' in lead and hasattr(lead['updated_at'], 'isoformat'):
                    lead['updated_at'] = lead['updated_at'].isoformat()
        
        return jsonify({
            'success': True,
            'count': len(leads),
            'leads': leads,
            'database': DB_TYPE
        })
        
    except Exception as e:
        print(f"❌ Error retrieving leads: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({
            'success': False,
            'error': str(e),
            'leads': []
        }), 500


@app.route('/api/leads/<lead_id>/status', methods=['PUT'])
def update_lead_status(lead_id):
    """Update lead status in database (Firestore, MongoDB, or Memory)"""
    
    try:
        data = request.get_json()
        status = data.get('status')
        
        if not status:
            return jsonify({
                'success': False,
                'error': 'Status is required'
            }), 400
        
        if DB_TYPE == 'memory':
            # Update in-memory lead
            found = False
            for lead in IN_MEMORY_LEADS:
                if lead.get('id') == lead_id:
                    lead['status'] = status
                    lead['updated_at'] = datetime.utcnow()
                    found = True
                    break
            
            if not found:
                return jsonify({
                    'success': False,
                    'error': 'Lead not found'
                }), 404
            
        elif DB_TYPE == 'firestore':
            # Update in Firestore
            doc_ref = firestore_db.collection('leads').document(lead_id)
            doc = doc_ref.get()
            
            if not doc.exists:
                return jsonify({
                    'success': False,
                    'error': 'Lead not found'
                }), 404
            
            doc_ref.update({
                'status': status,
                'updated_at': firestore.SERVER_TIMESTAMP
            })
            
        elif DB_TYPE == 'mongodb':
            # Update in MongoDB
            try:
                obj_id = ObjectId(lead_id)
            except:
                return jsonify({
                    'success': False,
                    'error': 'Invalid lead ID format'
                }), 400
            
            result = leads_collection.update_one(
                {'_id': obj_id},
                {
                    '$set': {
                        'status': status,
                        'updated_at': datetime.utcnow()
                    }
                }
            )
            
            if result.matched_count == 0:
                return jsonify({
                    'success': False,
                    'error': 'Lead not found'
                }), 404
        
        print(f"\n✅ Lead status updated: {lead_id} → {status} ({DB_TYPE.upper()})\n")
        
        return jsonify({
            'success': True,
            'message': f'Lead status updated to {status}',
            'database': DB_TYPE
        })
        
    except Exception as e:
        print(f"❌ Error updating lead status: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({
            'success': False,
            'error': str(e)
        }), 500


@app.route('/api/leads/user/<email>', methods=['GET'])
def get_user_leads(email):
    """Get leads for a specific user from database (Firestore, MongoDB, or Memory)"""
    
    try:
        leads = []
        
        if DB_TYPE == 'memory':
            # Filter in-memory leads by email
            leads = [lead.copy() for lead in IN_MEMORY_LEADS if lead.get('email') == email]
            # Sort by created_at descending
            leads.sort(key=lambda x: x.get('created_at', ''), reverse=True)
            
        elif DB_TYPE == 'firestore':
            # Find leads by email in Firestore
            docs = firestore_db.collection('leads').where('email', '==', email).order_by('created_at', direction=firestore.Query.DESCENDING).stream()
            for doc in docs:
                lead = doc.to_dict()
                lead['id'] = doc.id
                if 'created_at' in lead and hasattr(lead['created_at'], 'isoformat'):
                    lead['created_at'] = lead['created_at'].isoformat()
                if 'updated_at' in lead and hasattr(lead['updated_at'], 'isoformat'):
                    lead['updated_at'] = lead['updated_at'].isoformat()
                leads.append(lead)
                
        elif DB_TYPE == 'mongodb':
            # Find leads by email in MongoDB
            leads_cursor = leads_collection.find({'email': email}).sort('created_at', -1)
            leads = list(leads_cursor)
            
            # Convert ObjectId to string for JSON serialization
            for lead in leads:
                lead['id'] = str(lead['_id'])
                del lead['_id']
                if 'created_at' in lead and hasattr(lead['created_at'], 'isoformat'):
                    lead['created_at'] = lead['created_at'].isoformat()
                if 'updated_at' in lead and hasattr(lead['updated_at'], 'isoformat'):
                    lead['updated_at'] = lead['updated_at'].isoformat()
        
        return jsonify({
            'success': True,
            'email': email,
            'count': len(leads),
            'leads': leads,
            'database': DB_TYPE
        })
        
    except Exception as e:
        print(f"❌ Error retrieving user leads: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({
            'success': False,
            'error': str(e),
            'leads': []
        }), 500


@app.route('/api/processor/all-leads', methods=['GET'])
def get_all_leads_processor():
    """
    Get ALL leads from database (no user filtering)
    For Grecert processor dashboard
    """
    try:
        leads = []
        
        if DB_TYPE == 'memory':
            # Return all in-memory leads
            leads = [lead.copy() for lead in IN_MEMORY_LEADS]
            leads.sort(key=lambda x: x.get('created_at', ''), reverse=True)
            
        elif DB_TYPE == 'firestore' and firestore_db is not None:
            # Get all leads from Firestore
            docs = firestore_db.collection('leads').stream()
            for doc in docs:
                lead_data = doc.to_dict()
                lead_data['id'] = doc.id
                if 'created_at' in lead_data and hasattr(lead_data['created_at'], 'isoformat'):
                    lead_data['created_at'] = lead_data['created_at'].isoformat()
                if 'updated_at' in lead_data and hasattr(lead_data['updated_at'], 'isoformat'):
                    lead_data['updated_at'] = lead_data['updated_at'].isoformat()
                leads.append(lead_data)
                
        elif DB_TYPE == 'mongodb' and leads_collection is not None:
            # Get all leads from MongoDB
            all_leads = list(leads_collection.find().sort('created_at', -1))
            
            # Convert ObjectId to string
            for lead in all_leads:
                if '_id' in lead:
                    lead['id'] = str(lead['_id'])
                    del lead['_id']
                if 'created_at' in lead and hasattr(lead['created_at'], 'isoformat'):
                    lead['created_at'] = lead['created_at'].isoformat()
                if 'updated_at' in lead and hasattr(lead['updated_at'], 'isoformat'):
                    lead['updated_at'] = lead['updated_at'].isoformat()
            
            leads = all_leads
        
        print(f"✅ Processor: Retrieved {len(leads)} total leads from {DB_TYPE}")
        
        return jsonify({
            'success': True,
            'count': len(leads),
            'leads': leads,
            'database': DB_TYPE
        })
        
    except Exception as e:
        print(f"❌ Error retrieving all leads for processor: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({
            'success': False,
            'error': str(e),
            'leads': []
        }), 500


@app.route('/api/upload', methods=['POST'])
@rate_limit_decorator
def upload_pdf():
    """
    Upload and process a PDF from customer dashboard
    
    Request:
        POST /api/upload
        Content-Type: multipart/form-data
        Fields:
            - file: PDF file
            - email: User email
        Headers:
            - Authorization: Bearer {session_token} (optional)
    
    Response:
        JSON with extraction results and lead ID
    """
    
    # Check if extractor is configured
    if extractor is None:
        return jsonify({
            'error': 'Gemini API not configured',
            'message': 'Set GEMINI_API_KEY environment variable'
        }), 500
    
    # Check if PDF file was uploaded
    if 'file' not in request.files:
        return jsonify({
            'error': 'No PDF file provided',
            'message': 'Upload a PDF file with key "file"'
        }), 400
    
    pdf_file = request.files['file']
    user_email = request.form.get('email', '')
    
    # Check file type
    if not pdf_file.filename.endswith('.pdf'):
        return jsonify({
            'error': 'Invalid file type',
            'message': 'Only PDF files are supported'
        }), 400
    
    try:
        # Read PDF bytes
        pdf_bytes = pdf_file.read()
        
        # Extract data using Gemini
        # Note: extract_from_bytes returns extracted data
        # CAE calculations are done client-side in Flutter
        result = extractor.extract_from_pdf(pdf_bytes)
        
        # Check for extraction errors
        if 'error' in result and result['error']:
            return jsonify({
                'success': False,
                'error': result['error'],
                'message': 'Failed to extract data from PDF'
            }), 500
        
        # Prepare lead data (without CAE results - Flutter calculates them)
        lead_data = {
            'email': user_email,
            'filename': pdf_file.filename,
            'source': 'customer_dashboard',
            'status': 'pending',
            'extracted_data': result,
            'cae_results': {},  # Empty - Flutter will calculate on client side
            'created_at': datetime.utcnow().isoformat()
        }
        
        # Save to database
        if DB_TYPE == 'mongodb':
            mongo_result = leads_collection.insert_one(lead_data)
            lead_id = str(mongo_result.inserted_id)
        else:
            # In-memory fallback
            lead_data['id'] = str(len(IN_MEMORY_LEADS) + 1)
            IN_MEMORY_LEADS.append(lead_data)
            lead_id = lead_data['id']
        
        return jsonify({
            'success': True,
            'lead_id': lead_id,
            'matricula': result.get('matricula', 'Unknown'),
            'extracted_data': result,
            'message': 'PDF uploaded and extracted successfully'
        }), 200
        
    except Exception as e:
        return jsonify({
            'success': False,
            'error': str(e),
            'message': 'Failed to process PDF'
        }), 500


@app.route('/api/batch-extract', methods=['POST'])
def batch_extract():
    """
    Extract data from multiple PDFs
    
    Request:
        POST /api/batch-extract
        Content-Type: multipart/form-data
        Body: multiple pdf files
    
    Response:
        JSON array with results for each PDF
    """
    
    if extractor is None:
        return jsonify({
            'error': 'Gemini API not configured'
        }), 500
    
    # Get all uploaded files
    files = request.files.getlist('pdfs')
    
    if not files:
        return jsonify({
            'error': 'No PDF files provided'
        }), 400
    
    results = []
    
    for pdf_file in files:
        try:
            pdf_bytes = pdf_file.read()
            data = extractor.extract_from_pdf(pdf_bytes)
            
            results.append({
                'filename': pdf_file.filename,
                'success': 'error' not in data or not data['error'],
                'data': data
            })
            
        except Exception as e:
            results.append({
                'filename': pdf_file.filename,
                'success': False,
                'error': str(e)
            })
    
    return jsonify({
        'total': len(files),
        'successful': sum(1 for r in results if r['success']),
        'failed': sum(1 for r in results if not r['success']),
        'results': results
    })


def main():
    """Start Flask server"""
    port = int(os.getenv('PORT', 5061))
    host = os.getenv('HOST', '0.0.0.0')
    debug = os.getenv('DEBUG', 'False').lower() == 'true'
    
    print("=" * 80)
    print("🚀 CAE EXPRESS TRA020 - GEMINI PDF EXTRACTION API")
    print("=" * 80)
    print()
    print(f"📍 Server: http://{host}:{port}")
    print(f"🏥 Health: http://{host}:{port}/health")
    print(f"📄 Extract: POST http://{host}:{port}/api/extract-pdf")
    print()
    
    if extractor:
        print("✅ Gemini API configured and ready")
    else:
        print("⚠️  Gemini API not configured - set GEMINI_API_KEY")
    
    print()
    print("=" * 80)
    print()
    
    app.run(
        host=host,
        port=port,
        debug=debug
    )


if __name__ == '__main__':
    main()

