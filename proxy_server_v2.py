#!/usr/bin/env python3
"""
Simple reverse proxy server for CAE Checker
Routes /api/* requests to backend API (port 5061)
Serves static files from build/web for everything else
"""

from http.server import HTTPServer, BaseHTTPRequestHandler
import urllib.request
import urllib.error
import os
import sys
import mimetypes

BACKEND_HOST = 'localhost'
BACKEND_PORT = 5061  # PDF extraction and health check
MONGODB_BACKEND_PORT = 5062  # MongoDB leads database
PROXY_PORT = 5060
STATIC_DIR = '/home/user/flutter_app_tra020/build/web'

class ProxyHandler(BaseHTTPRequestHandler):
    
    def send_cors_headers(self):
        """Send CORS headers - relaxed for Firebase authentication"""
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type, Authorization')
        # Remove restrictive headers that block Firebase popup authentication
        # X-Frame-Options and Content-Security-Policy removed for Firebase compatibility
    
    def do_OPTIONS(self):
        """Handle CORS preflight requests"""
        self.send_response(200)
        self.send_cors_headers()
        self.end_headers()
    
    def do_HEAD(self):
        """Handle HEAD requests - same as GET but without body"""
        if self.path.startswith('/api/'):
            # API endpoints don't support HEAD
            self.send_error(405, 'Method Not Allowed')
        else:
            # Serve static file HEAD request
            try:
                file_path = self.path.split('?')[0]
                if file_path == '/':
                    file_path = '/index.html'
                
                full_path = os.path.join(STATIC_DIR, file_path.lstrip('/'))
                
                if not os.path.abspath(full_path).startswith(STATIC_DIR):
                    self.send_error(403, 'Forbidden')
                    return
                
                if not os.path.exists(full_path):
                    self.send_error(404, 'File Not Found')
                    return
                
                if os.path.isdir(full_path):
                    index_path = os.path.join(full_path, 'index.html')
                    if os.path.exists(index_path):
                        full_path = index_path
                    else:
                        self.send_error(403, 'Directory listing not allowed')
                        return
                
                # Send headers only (no body)
                self.send_response(200)
                content_type, _ = mimetypes.guess_type(full_path)
                if content_type:
                    self.send_header('Content-Type', content_type)
                self.send_header('Content-Length', os.path.getsize(full_path))
                self.send_cors_headers()
                self.end_headers()
                
            except Exception as e:
                print(f'❌ Error handling HEAD request: {e}')
                self.send_error(500, f'Internal Server Error: {e}')
    
    def do_GET(self):
        """Handle GET requests"""
        if self.path.startswith('/api/'):
            print(f'🔗 Proxying GET {self.path} to backend')
            self.proxy_request('GET')
        else:
            print(f'📄 Serving static file: {self.path}')
            self.serve_static_file()
    
    def do_POST(self):
        """Handle POST requests"""
        if self.path.startswith('/api/'):
            print(f'🔗 Proxying POST {self.path} to backend')
            self.proxy_request('POST')
        else:
            self.send_error(404, 'Not Found')
    
    def do_PUT(self):
        """Handle PUT requests"""
        if self.path.startswith('/api/'):
            print(f'🔗 Proxying PUT {self.path} to backend')
            self.proxy_request('PUT')
        else:
            self.send_error(404, 'Not Found')
    
    def serve_static_file(self):
        """Serve static files from build/web"""
        try:
            # Clean path and convert to file path
            file_path = self.path.split('?')[0]  # Remove query string
            if file_path == '/':
                file_path = '/index.html'
            
            full_path = os.path.join(STATIC_DIR, file_path.lstrip('/'))
            
            # Security check - prevent directory traversal
            if not os.path.abspath(full_path).startswith(STATIC_DIR):
                self.send_error(403, 'Forbidden')
                return
            
            # Check if file exists
            if not os.path.exists(full_path):
                self.send_error(404, 'File Not Found')
                return
            
            # Check if it's a directory
            if os.path.isdir(full_path):
                # Try index.html
                index_path = os.path.join(full_path, 'index.html')
                if os.path.exists(index_path):
                    full_path = index_path
                else:
                    self.send_error(403, 'Directory listing not allowed')
                    return
            
            # Read and serve file
            with open(full_path, 'rb') as f:
                content = f.read()
            
            # Send response
            self.send_response(200)
            
            # Guess content type
            content_type, _ = mimetypes.guess_type(full_path)
            if content_type:
                self.send_header('Content-Type', content_type)
            
            self.send_header('Content-Length', len(content))
            self.send_cors_headers()
            self.end_headers()
            
            self.wfile.write(content)
            
        except Exception as e:
            print(f'❌ Error serving static file: {e}')
            self.send_error(500, f'Internal Server Error: {e}')
    
    def proxy_request(self, method):
        """Proxy request to backend API"""
        try:
            # Route to appropriate backend based on endpoint
            backend_path = self.path
            
            # Determine which backend to use
            if backend_path.startswith('/api/leads') or backend_path.startswith('/api/save-lead'):
                # MongoDB backend for lead storage (port 5062)
                backend_port = MONGODB_BACKEND_PORT
            else:
                # PDF extraction backend (port 5061)
                backend_port = BACKEND_PORT
            
            # SPECIAL CASE: Health endpoint is at /health (no /api prefix)
            if backend_path.startswith('/api/health'):
                backend_path = backend_path.replace('/api/health', '/health', 1)
            
            # Build backend URL
            backend_url = f'http://{BACKEND_HOST}:{backend_port}{backend_path}'
            print(f'   → Backend URL: {backend_url} (port {backend_port})')
            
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
            
            # Send request to backend (180s timeout for Gemini AI processing)
            with urllib.request.urlopen(req, timeout=180) as response:
                # Send response back to client
                self.send_response(response.status)
                print(f'   ✅ Backend responded with {response.status}')
                
                # Copy response headers
                for header, value in response.headers.items():
                    if header.lower() not in ['transfer-encoding', 'connection']:
                        self.send_header(header, value)
                
                self.send_cors_headers()
                self.end_headers()
                
                # Copy response body
                response_body = response.read()
                self.wfile.write(response_body)
                
        except urllib.error.HTTPError as e:
            print(f'❌ Backend HTTP error {e.code}: {e.reason}')
            self.send_error(e.code, f'Backend error: {e.reason}')
        except urllib.error.URLError as e:
            print(f'❌ Backend connection error: {e.reason}')
            self.send_error(502, f'Backend unavailable: {e.reason}')
        except Exception as e:
            print(f'❌ Proxy error: {e}')
            import traceback
            traceback.print_exc()
            self.send_error(500, f'Internal proxy error: {e}')

def main():
    print('=' * 80)
    print('🚀 CAE Checker Proxy Server v2')
    print('=' * 80)
    print()
    print(f'📁 Static files: {STATIC_DIR}')
    print(f'🔗 Backend API: http://{BACKEND_HOST}:{BACKEND_PORT}')
    print(f'🌐 Proxy server: http://0.0.0.0:{PROXY_PORT}')
    print()
    print('📋 Routes:')
    print(f'   /api/*     → Backend API ({BACKEND_HOST}:{BACKEND_PORT})')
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
