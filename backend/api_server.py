#!/usr/bin/env python3
"""
Flask API Server for Gemini-based PDF Extraction
Serves CAE Express TRA020 Flutter app
"""

from flask import Flask, request, jsonify
from flask_cors import CORS
import os
import sys
from gemini_pdf_extractor import GeminiPDFExtractor

app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter web app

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
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'service': 'CAE Express TRA020 - Gemini PDF Extractor',
        'gemini_configured': extractor is not None
    })


@app.route('/api/extract-pdf', methods=['POST'])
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
