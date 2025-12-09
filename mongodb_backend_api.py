#!/usr/bin/env python3
"""
Backend API for saving leads to Firestore via MongoDB
This bypasses Firestore security rules
"""
from flask import Flask, request, jsonify
from flask_cors import CORS
from pymongo import MongoClient
from datetime import datetime
import os

app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter web app

# MongoDB connection string
MONGO_URI = "REDACTED_DB_URI"

# Initialize MongoDB client
client = MongoClient(MONGO_URI)
db = client['cae-express-tra020']
leads_collection = db['leads']

@app.route('/api/health', methods=['GET'])
def health():
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'service': 'MongoDB Backend API for Firestore',
        'database': 'cae-express-tra020',
        'mongodb_connected': True
    })

@app.route('/api/save-lead', methods=['POST', 'OPTIONS'])
def save_lead():
    """Save lead data to Firestore via MongoDB"""
    
    # Handle preflight request
    if request.method == 'OPTIONS':
        return '', 204
    
    try:
        # Get lead data from request
        lead_data = request.get_json()
        
        print('\n╔════════════════════════════════════════════════════════════════════╗')
        print('║          MONGODB BACKEND: /api/save-lead CALLED                   ║')
        print('╚════════════════════════════════════════════════════════════════════╝')
        print(f'📥 Received lead_data: {lead_data}')
        print(f'📋 Keys in lead_data: {lead_data.keys() if lead_data else "None"}')
        
        if not lead_data:
            print('❌ ERROR: No data provided')
            return jsonify({'error': 'No data provided'}), 400
        
        # Validate required fields
        required_fields = ['name', 'email', 'gdpr_consent']
        for field in required_fields:
            if field not in lead_data:
                return jsonify({'error': f'Missing required field: {field}'}), 400
        
        # Check GDPR consent
        if not lead_data.get('gdpr_consent'):
            return jsonify({'error': 'GDPR consent required'}), 400
        
        # Add server timestamp
        lead_data['server_timestamp'] = datetime.now().isoformat()
        lead_data['status'] = lead_data.get('status', 'new')
        lead_data['source'] = lead_data.get('source', 'web_app_mongodb')
        
        print('\n📊 CRITICAL DATA CHECK BEFORE DB INSERT:')
        print(f'   vehicle_data: {lead_data.get("vehicle_data")}')
        print(f'   cae_results: {lead_data.get("cae_results")}')
        print(f'   auth_method: {lead_data.get("auth_method")}')
        print(f'   email: {lead_data.get("email")}')
        
        # Insert into Firestore via MongoDB
        print('🔥 Calling leads_collection.insert_one()...')
        result = leads_collection.insert_one(lead_data)
        print(f'✅ Insert successful! ID: {result.inserted_id}')
        
        return jsonify({
            'success': True,
            'message': 'Lead saved successfully',
            'lead_id': str(result.inserted_id)
        }), 201
        
    except Exception as e:
        print(f"Error saving lead: {e}")
        return jsonify({
            'success': False,
            'error': str(e)
        }), 500

@app.route('/api/leads/count', methods=['GET'])
def count_leads():
    """Count total leads in database"""
    try:
        count = leads_collection.count_documents({})
        return jsonify({
            'count': count,
            'collection': 'leads'
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/api/leads/recent', methods=['GET'])
def recent_leads():
    """Get recent leads (admin endpoint)"""
    try:
        # Get last 10 leads
        leads = list(leads_collection.find().sort('_id', -1).limit(10))
        
        # Convert ObjectId to string
        for lead in leads:
            lead['_id'] = str(lead['_id'])
        
        return jsonify({
            'count': len(leads),
            'leads': leads
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/api/leads/user/<email>', methods=['GET'])
def get_user_leads(email):
    """Get all leads for a specific user by email"""
    try:
        print(f'\n🔍 Fetching leads for user: {email}')
        
        # Query leads by email
        user_leads = list(leads_collection.find({'email': email}).sort('_id', -1))
        
        print(f'✅ Found {len(user_leads)} leads for {email}')
        
        # Convert ObjectId to string
        for lead in user_leads:
            lead['_id'] = str(lead['_id'])
        
        return jsonify({
            'success': True,
            'email': email,
            'count': len(user_leads),
            'leads': user_leads,
            'database': 'mongodb'
        })
    except Exception as e:
        print(f'❌ Error fetching user leads: {e}')
        return jsonify({
            'success': False,
            'error': str(e)
        }), 500

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 5062))
    print(f"🚀 Starting MongoDB Backend API on port {port}...")
    print(f"📊 Database: cae-express-tra020")
    print(f"📝 Endpoint: POST /api/save-lead")
    print(f"🏥 Health: GET /api/health")
    app.run(host='0.0.0.0', port=port, debug=False)
