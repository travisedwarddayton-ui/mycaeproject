#!/usr/bin/env python3
"""
Simple reverse proxy server for CAE Checker
Routes /api/* requests to backend API (port 5061)
Serves static files from build/web for everything else
"""

from http.server import HTTPServer, SimpleHTTPRequestHandler
import urllib.request
import urllib.error
import os
import sys

BACKEND_HOST = 'localhost'
PDF_API_PORT = 5061      # PDF extraction with Gemini
MONGODB_API_PORT = 5062  # Data storage to MongoDB
LOGGER_PORT = 5063       # Frontend logging
PROXY_PORT = 5060
STATIC_DIR = '/home/user/flutter_app_tra020/build/web'

class ProxyHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=STATIC_DIR, **kwargs)
    
    def translate_path(self, path):
        """Override translate_path to prevent handling /api/ as static files"""
        if path.startswith('/api/'):
            # Don't translate API paths - they'll be proxied
            return None
        return super().translate_path(path)
    
    def end_headers(self):
        # Add CORS headers
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type, Authorization')
        self.send_header('X-Frame-Options', 'ALLOWALL')
        self.send_header('Content-Security-Policy', 'frame-ancestors *')
        super().end_headers()
    
    def do_OPTIONS(self):
        """Handle CORS preflight requests"""
        self.send_response(200)
        self.end_headers()
    
    def do_GET(self):
        """Handle GET requests - proxy API calls, serve static files otherwise"""
        print(f'🔍 GET {self.path} - API check: {self.path.startswith("/api/")}')
        if self.path.startswith('/api/'):
            print(f'   → Proxying to backend')
            self.proxy_request('GET')
        else:
            print(f'   → Serving static file')
            super().do_GET()
    
    def do_POST(self):
        """Handle POST requests - proxy to backend API"""
        if self.path.startswith('/api/'):
            self.proxy_request('POST')
        else:
            self.send_error(404, 'Not Found')
    
    def do_PUT(self):
        """Handle PUT requests - proxy to backend API"""
        if self.path.startswith('/api/'):
            self.proxy_request('PUT')
        else:
            self.send_error(404, 'Not Found')
    
    def proxy_request(self, method):
        """Proxy request to backend API"""
        try:
            # Route to appropriate backend based on endpoint
            if self.path.startswith('/api/log-frontend'):
                # Frontend logging
                backend_url = f'http://{BACKEND_HOST}:{LOGGER_PORT}/api/log'
            elif self.path.startswith('/api/save-lead') or self.path.startswith('/api/leads'):
                # MongoDB data storage
                backend_url = f'http://{BACKEND_HOST}:{MONGODB_API_PORT}{self.path}'
            else:
                # PDF extraction with Gemini (default for /api/extract-pdf, etc.)
                backend_url = f'http://{BACKEND_HOST}:{PDF_API_PORT}{self.path}'
            
            # Read request body for POST/PUT
            content_length = int(self.headers.get('Content-Length', 0))
            body = self.rfile.read(content_length) if content_length > 0 else None
            
            # Create request
            req = urllib.request.Request(
                backend_url,
                data=body,
                method=method
            )
            
            # Copy relevant headers
            for header in ['Content-Type', 'Authorization']:
                if header in self.headers:
                    req.add_header(header, self.headers[header])
            
            # Send request to backend (120s timeout for Gemini API)
            with urllib.request.urlopen(req, timeout=120) as response:
                # Send response back to client
                self.send_response(response.status)
                
                # Copy response headers
                for header, value in response.headers.items():
                    if header.lower() not in ['transfer-encoding', 'connection']:
                        self.send_header(header, value)
                
                self.end_headers()
                
                # Copy response body
                self.wfile.write(response.read())
                
        except urllib.error.HTTPError as e:
            print(f'❌ Backend HTTP error {e.code}: {e.reason}')
            self.send_error(e.code, e.reason)
        except urllib.error.URLError as e:
            print(f'❌ Backend connection error: {e.reason}')
            self.send_error(502, f'Backend unavailable: {e.reason}')
        except Exception as e:
            print(f'❌ Proxy error: {e}')
            self.send_error(500, f'Internal proxy error: {e}')

def main():
    print('=' * 80)
    print('🚀 CAE Checker Proxy Server')
    print('=' * 80)
    print()
    print(f'📁 Static files: {STATIC_DIR}')
    print(f'🔗 PDF API: http://{BACKEND_HOST}:{PDF_API_PORT}')
    print(f'🔗 MongoDB API: http://{BACKEND_HOST}:{MONGODB_API_PORT}')
    print(f'🔗 Logger API: http://{BACKEND_HOST}:{LOGGER_PORT}')
    print(f'🌐 Proxy server: http://0.0.0.0:{PROXY_PORT}')
    print()
    print('📋 Routes:')
    print(f'   /api/extract-pdf  → PDF API ({BACKEND_HOST}:{PDF_API_PORT})')
    print(f'   /api/save-lead    → MongoDB API ({BACKEND_HOST}:{MONGODB_API_PORT})')
    print(f'   /api/log-frontend → Logger API ({BACKEND_HOST}:{LOGGER_PORT})')
    print(f'   /*         → Static files ({STATIC_DIR})')
    print()
    print('=' * 80)
    print()
    
    # Check if static directory exists
    if not os.path.exists(STATIC_DIR):
        print(f'❌ ERROR: Static directory not found: {STATIC_DIR}')
        print('   Run: cd /home/user/flutter_app_tra020 && flutter build web --release')
        sys.exit(1)
    
    # Start server
    httpd = HTTPServer(('0.0.0.0', PROXY_PORT), ProxyHandler)
    print(f'✅ Proxy server running on port {PROXY_PORT}')
    print('   Press Ctrl+C to stop')
    print()
    
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print('\n⏹️  Server stopped')
        sys.exit(0)

if __name__ == '__main__':
    main()
