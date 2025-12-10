#!/usr/bin/env python3
"""
Proxy Server for Flutter Web App
Serves static files from build/web and proxies API requests to backend on port 5061
"""
import http.server
import socketserver
import urllib.request
import urllib.error
import json
from pathlib import Path

PORT = 5060
BACKEND_PORT = 5061
STATIC_DIR = Path(__file__).parent / "build" / "web"

class ProxyHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(STATIC_DIR), **kwargs)
    
    def end_headers(self):
        # CORS headers for cross-origin requests
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type, Authorization')
        self.send_header('X-Frame-Options', 'ALLOWALL')
        self.send_header('Content-Security-Policy', 'frame-ancestors *')
        super().end_headers()
    
    def do_OPTIONS(self):
        self.send_response(200)
        self.end_headers()
    
    def do_GET(self):
        # Proxy API requests to backend
        if self.path.startswith('/api/'):
            self.proxy_request('GET')
        else:
            # Serve static files
            super().do_GET()
    
    def do_POST(self):
        # Proxy API requests to backend
        if self.path.startswith('/api/'):
            self.proxy_request('POST')
        else:
            self.send_response(404)
            self.end_headers()
    
    def do_PUT(self):
        # Proxy API requests to backend
        if self.path.startswith('/api/'):
            self.proxy_request('PUT')
        else:
            self.send_response(404)
            self.end_headers()
    
    def do_DELETE(self):
        # Proxy API requests to backend
        if self.path.startswith('/api/'):
            self.proxy_request('DELETE')
        else:
            self.send_response(404)
            self.end_headers()
    
    def proxy_request(self, method):
        """Proxy request to backend API server"""
        try:
            # Build backend URL
            backend_url = f'http://localhost:{BACKEND_PORT}{self.path}'
            
            # Read request body for POST/PUT
            content_length = int(self.headers.get('Content-Length', 0))
            body = self.rfile.read(content_length) if content_length > 0 else None
            
            # Create request
            headers = {
                'Content-Type': self.headers.get('Content-Type', 'application/json'),
                'Authorization': self.headers.get('Authorization', ''),
            }
            
            req = urllib.request.Request(
                backend_url,
                data=body,
                headers=headers,
                method=method
            )
            
            # Forward request to backend
            with urllib.request.urlopen(req, timeout=30) as response:
                # Send response
                self.send_response(response.status)
                
                # Forward response headers
                for header, value in response.headers.items():
                    if header.lower() not in ['server', 'date', 'content-length']:
                        self.send_header(header, value)
                
                # Read response body
                response_body = response.read()
                self.send_header('Content-Length', len(response_body))
                self.end_headers()
                
                # Write response body
                self.wfile.write(response_body)
                
        except urllib.error.HTTPError as e:
            # Forward HTTP errors
            self.send_response(e.code)
            self.send_header('Content-Type', 'application/json')
            error_body = e.read()
            self.send_header('Content-Length', len(error_body))
            self.end_headers()
            self.wfile.write(error_body)
            
        except Exception as e:
            # Internal server error
            print(f"❌ Proxy error: {e}")
            self.send_response(500)
            self.send_header('Content-Type', 'application/json')
            error_msg = json.dumps({'error': 'Proxy error', 'details': str(e)}).encode()
            self.send_header('Content-Length', len(error_msg))
            self.end_headers()
            self.wfile.write(error_msg)
    
    def log_message(self, format, *args):
        """Custom logging"""
        if self.path.startswith('/api/'):
            print(f"🔄 API: {args[0]} → Backend:{BACKEND_PORT}")
        # Suppress static file logs for cleaner output

if __name__ == '__main__':
    with socketserver.TCPServer(('0.0.0.0', PORT), ProxyHandler) as httpd:
        print(f"🚀 Proxy server running on port {PORT}")
        print(f"   📁 Static files: {STATIC_DIR}")
        print(f"   🔄 API proxy: localhost:{BACKEND_PORT}")
        print(f"   ✅ Ready to serve requests!")
        httpd.serve_forever()
