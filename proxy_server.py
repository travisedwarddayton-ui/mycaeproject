#!/usr/bin/env python3
"""
Proxy server that serves Flutter web app and forwards API requests to backend
Port 5060: Flutter web app + API proxy
Port 5061: Backend API server
"""

import http.server
import socketserver
import urllib.request
import urllib.error
import json
import os

class ProxyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith('/api/'):
            self.proxy_to_backend()
        else:
            super().do_GET()
    
    def do_POST(self):
        if self.path.startswith('/api/'):
            self.proxy_to_backend()
        else:
            self.send_error(404)
    
    def do_PUT(self):
        if self.path.startswith('/api/'):
            self.proxy_to_backend()
        else:
            self.send_error(404)
    
    def do_OPTIONS(self):
        # Handle CORS preflight
        self.send_response(200)
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type, Authorization')
        self.end_headers()
    
    def proxy_to_backend(self):
        """Forward API requests to backend on port 5061"""
        try:
            # Build backend URL
            backend_url = f'http://localhost:5061{self.path}'
            
            # Get request body for POST/PUT
            content_length = self.headers.get('Content-Length')
            body = None
            if content_length:
                body = self.rfile.read(int(content_length))
            
            # Create request
            headers = {
                'Content-Type': self.headers.get('Content-Type', 'application/json'),
                'Authorization': self.headers.get('Authorization', '')
            }
            
            req = urllib.request.Request(
                backend_url,
                data=body,
                headers={k: v for k, v in headers.items() if v},
                method=self.command
            )
            
            # Forward request to backend
            with urllib.request.urlopen(req, timeout=10) as response:
                # Send response
                self.send_response(response.status)
                
                # Copy headers
                for header, value in response.headers.items():
                    if header.lower() not in ['transfer-encoding', 'connection']:
                        self.send_header(header, value)
                
                # Add CORS headers
                self.send_header('Access-Control-Allow-Origin', '*')
                self.end_headers()
                
                # Copy body
                self.wfile.write(response.read())
        
        except urllib.error.HTTPError as e:
            # Forward error response
            self.send_response(e.code)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Access-Control-Allow-Origin', '*')
            self.end_headers()
            self.wfile.write(e.read())
        
        except Exception as e:
            # Server error
            self.send_response(500)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Access-Control-Allow-Origin', '*')
            self.end_headers()
            error_response = json.dumps({
                'error': 'Proxy error',
                'message': str(e)
            }).encode()
            self.wfile.write(error_response)
    
    def end_headers(self):
        # Add CORS headers to all responses
        if not self.path.startswith('/api/'):
            self.send_header('Access-Control-Allow-Origin', '*')
        super().end_headers()

def main():
    PORT = 5060
    WEB_DIR = os.path.join(os.path.dirname(__file__), 'build', 'web')
    
    os.chdir(WEB_DIR)
    
    with socketserver.TCPServer(("0.0.0.0", PORT), ProxyHandler) as httpd:
        print("=" * 80)
        print("🚀 CAE CHECKER - PROXY SERVER")
        print("=" * 80)
        print(f"📍 Flutter Web App: http://0.0.0.0:{PORT}")
        print(f"🔄 Proxying /api/* to: http://localhost:5061/api/*")
        print("=" * 80)
        print()
        httpd.serve_forever()

if __name__ == '__main__':
    main()
