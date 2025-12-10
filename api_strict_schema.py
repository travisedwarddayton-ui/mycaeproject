#!/usr/bin/env python3
"""
API endpoint serving strict OUTPUT SCHEMA
GET /api/v2/vehicle/{matricula}
"""

from flask import Flask, jsonify, request
from flask_cors import CORS
import requests
import sys
sys.path.append('/home/user/flutter_app_tra020')
from transform_to_strict_schema import transform_lead_to_schema

app = Flask(__name__)
CORS(app)

BACKEND_URL = 'http://localhost:5061'

@app.route('/api/v2/vehicles/<email>', methods=['GET'])
def get_vehicles_strict(email):
    """Get all vehicles for user in strict schema"""
    try:
        response = requests.get(f'{BACKEND_URL}/api/leads/user/{email}')
        data = response.json()
        
        if not data.get('success') or not data.get('leads'):
            return jsonify({"success": False, "error": "No vehicles found"}), 404
        
        transformed_leads = []
        for lead in data['leads']:
            try:
                transformed = transform_lead_to_schema(lead)
                transformed_leads.append(transformed)
            except Exception as e:
                print(f"Error transforming lead: {e}")
        
        return jsonify({
            "success": True,
            "count": len(transformed_leads),
            "vehicles": transformed_leads
        })
    except Exception as e:
        return jsonify({"success": False, "error": str(e)}), 500

@app.route('/api/v2/vehicle/<matricula>', methods=['GET'])
def get_vehicle_strict(matricula):
    """Get single vehicle by matricula in strict schema"""
    try:
        email = request.args.get('email', 'travisedwarddayton@gmail.com')
        response = requests.get(f'{BACKEND_URL}/api/leads/user/{email}')
        data = response.json()
        
        if not data.get('success') or not data.get('leads'):
            return jsonify({"success": False, "error": "No vehicles found"}), 404
        
        # Find vehicle by matricula
        for lead in data['leads']:
            vehicle_data = lead.get('vehicle_data', {})
            if vehicle_data.get('matricula') == matricula:
                transformed = transform_lead_to_schema(lead)
                return jsonify(transformed)
        
        return jsonify({"success": False, "error": "Vehicle not found"}), 404
    except Exception as e:
        return jsonify({"success": False, "error": str(e)}), 500

@app.route('/health', methods=['GET'])
def health():
    return jsonify({"status": "healthy", "api": "strict_schema_v2"})

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5062, debug=False)
