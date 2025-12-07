#!/usr/bin/env python3
"""
Proxy server to serve Flutter web app and proxy Gemini API requests
"""
from http.server import HTTPServer, SimpleHTTPRequestHandler
import urllib.request
import os

PORT = 5060
GEMINI_BACKEND_URL = "http://localhost:5061"  # Gemini PDF extraction
MONGODB_BACKEND_URL = "http://localhost:5062"  # MongoDB lead storage

class ProxyHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        # Change to build/web directory
        os.chdir('/home/user/flutter_app_tra020/build/web')
        super().__init__(*args, **kwargs)
    
    def end_headers(self):
        # Add CORS headers for Firebase Auth popup compatibility
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type')
        
        # CRITICAL: Allow popup communication for Firebase Auth
        # Set Cross-Origin-Opener-Policy to allow popup window communication
        self.send_header('Cross-Origin-Opener-Policy', 'unsafe-none')
        
        # Allow embedding in iframes (if needed)
        self.send_header('X-Frame-Options', 'ALLOWALL')
        
        super().end_headers()
    
    def do_GET(self):
        if self.path.startswith('/api/'):
            self.proxy_request()
        else:
            super().do_GET()
    
    def do_POST(self):
        if self.path.startswith('/api/'):
            self.proxy_request()
        else:
            self.send_error(404)
    
    def do_OPTIONS(self):
        self.send_response(200)
        self.end_headers()
    
    def proxy_request(self):
        """Proxy API requests to backend"""
        try:
            # Route to appropriate backend based on endpoint
            if self.path.startswith('/api/save-lead') or \
               self.path.startswith('/api/leads/'):
                # MongoDB backend for lead storage
                backend_url = MONGODB_BACKEND_URL
                backend_path = self.path
            elif self.path == '/api/health':
                # Gemini backend health check
                backend_url = GEMINI_BACKEND_URL
                backend_path = '/health'
            else:
                # Gemini backend for PDF extraction
                backend_url = GEMINI_BACKEND_URL
                backend_path = self.path
            
            url = f"{backend_url}{backend_path}"
            
            # Get request body for POST
            content_length = self.headers.get('Content-Length')
            body = self.rfile.read(int(content_length)) if content_length else None
            
            # Create request
            req = urllib.request.Request(url, data=body, method=self.command)
            
            # Copy ALL headers (not just Content-Type)
            for header, value in self.headers.items():
                if header.lower() not in ['host', 'connection']:
                    req.add_header(header, value)
            
            print(f"🔄 Proxying: {self.command} {self.path} → {url}")
            print(f"   Content-Type: {self.headers.get('Content-Type')}")
            print(f"   Content-Length: {content_length}")
            
            # Send to backend
            with urllib.request.urlopen(req, timeout=60) as response:
                self.send_response(response.status)
                self.send_header('Content-Type', response.headers.get('Content-Type', 'application/json'))
                self.end_headers()
                self.wfile.write(response.read())
                
        except Exception as e:
            print(f"❌ Proxy error for {self.path}: {e}")
            import traceback
            traceback.print_exc()
            self.send_error(502, f"Backend error: {str(e)}")

if __name__ == '__main__':
    print(f"🚀 Proxy server starting on port {PORT}...")
    print(f"   Frontend: http://0.0.0.0:{PORT}")
    print(f"   Gemini Backend: {GEMINI_BACKEND_URL} (/api/extract-pdf, /api/health)")
    print(f"   MongoDB Backend: {MONGODB_BACKEND_URL} (/api/save-lead, /api/leads/*)")
    
    server = HTTPServer(('0.0.0.0', PORT), ProxyHandler)
    server.serve_forever()
