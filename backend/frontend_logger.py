#!/usr/bin/env python3
"""
Frontend Logger API
Receives logs from Flutter web app and writes them to a file
"""

from flask import Flask, request, jsonify
from flask_cors import CORS
from datetime import datetime
import os

app = Flask(__name__)
CORS(app)

LOG_FILE = '/tmp/flutter_frontend.log'

@app.route('/api/log', methods=['POST'])
def log_message():
    """Receive log message from frontend and write to file"""
    try:
        data = request.json
        message = data.get('message', '')
        level = data.get('level', 'INFO')
        timestamp = datetime.now().strftime('%Y-%m-%d %H:%M:%S.%f')[:-3]
        
        log_entry = f"[{timestamp}] [{level}] {message}\n"
        
        with open(LOG_FILE, 'a') as f:
            f.write(log_entry)
        
        return jsonify({'success': True}), 200
    except Exception as e:
        return jsonify({'success': False, 'error': str(e)}), 500

@app.route('/api/log/clear', methods=['POST'])
def clear_log():
    """Clear the log file"""
    try:
        with open(LOG_FILE, 'w') as f:
            f.write(f"=== Log cleared at {datetime.now()} ===\n")
        return jsonify({'success': True}), 200
    except Exception as e:
        return jsonify({'success': False, 'error': str(e)}), 500

if __name__ == '__main__':
    # Initialize log file
    with open(LOG_FILE, 'w') as f:
        f.write(f"=== Flutter Frontend Logger started at {datetime.now()} ===\n")
    
    print(f"📝 Frontend Logger API starting...")
    print(f"📄 Log file: {LOG_FILE}")
    print(f"🌐 API: http://0.0.0.0:5063/api/log")
    app.run(host='0.0.0.0', port=5063, debug=False)
