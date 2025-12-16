#!/usr/bin/env python3
"""
Simple HTTP server with proxy support for /api/* requests
- Serves static files from build/web/
- Proxies /api/* requests to localhost:5061
"""
import http.server
import socketserver
import urllib.request
import urllib.error
from urllib.parse import urlencode

PORT = 5060
PROXY_TARGET = "http://localhost:5061"

class ProxyHTTPRequestHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        # CORS headers for everything
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS, PUT, DELETE')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type, Authorization')
        self.send_header('X-Frame-Options', 'ALLOWALL')
        self.send_header('Content-Security-Policy', 'frame-ancestors *')
        
        # AGGRESSIVE CACHE BUSTING - Force browser to reload main.dart.js
        self.send_header('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
        self.send_header('Pragma', 'no-cache')
        self.send_header('Expires', '0')
        
        super().end_headers()

    def do_OPTIONS(self):
        self.send_response(200)
        self.end_headers()

    def do_GET(self):
        # Proxy API requests to port 5061
        if self.path.startswith('/api/'):
            self.proxy_request('GET')
        else:
            # Serve static files
            super().do_GET()

    def do_POST(self):
        # Proxy API POST requests
        if self.path.startswith('/api/'):
            self.proxy_request('POST')
        else:
            self.send_error(405, "Method Not Allowed")

    def proxy_request(self, method):
        """Proxy request to backend API on port 5061"""
        try:
            target_url = f"{PROXY_TARGET}{self.path}"
            print(f"\n🔄 Proxying {method} {self.path} -> {target_url}", flush=True)
            
            # Prepare request - preserve original Content-Type for multipart/form-data
            headers = {}
            if 'Content-Type' in self.headers:
                headers['Content-Type'] = self.headers['Content-Type']
            
            if method == 'POST':
                content_length = int(self.headers.get('Content-Length', 0))
                post_data = self.rfile.read(content_length) if content_length > 0 else None
                req = urllib.request.Request(target_url, data=post_data, headers=headers, method='POST')
            else:
                req = urllib.request.Request(target_url, headers=headers, method='GET')
            
            # Make request to backend
            with urllib.request.urlopen(req, timeout=120) as response:
                response_data = response.read()
                
                # Send response back to client
                self.send_response(response.status)
                self.send_header('Content-Type', response.headers.get('Content-Type', 'application/json'))
                self.send_header('Content-Length', len(response_data))
                self.end_headers()
                self.wfile.write(response_data)
                print(f"✅ Proxied {method} {self.path} -> {response.status}")
                
        except urllib.error.HTTPError as e:
            error_body = e.read().decode('utf-8') if hasattr(e, 'read') else str(e)
            print(f"❌ Proxy HTTPError {method} {self.path}: {e.code} {e.reason}", flush=True)
            print(f"   Error body: {error_body[:200]}", flush=True)
            self.send_error(e.code, e.reason)
        except Exception as e:
            print(f"❌ Proxy Exception {method} {self.path}: {type(e).__name__}: {str(e)}", flush=True)
            import traceback
            traceback.print_exc()
            self.send_error(500, str(e))

if __name__ == "__main__":
    import os
    os.chdir('/home/user/flutter_app_tra020/build/web')
    
    with socketserver.TCPServer(("0.0.0.0", PORT), ProxyHTTPRequestHandler) as httpd:
        print(f"🚀 Proxy server running on port {PORT}")
        print(f"   - Static files: /home/user/flutter_app_tra020/build/web")
        print(f"   - API proxy: /api/* -> {PROXY_TARGET}")
        httpd.serve_forever()
