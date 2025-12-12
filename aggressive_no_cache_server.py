#!/usr/bin/env python3
"""
AGGRESSIVE NO-CACHE HTTP Server with API Proxy
Absolutely prevents ANY browser caching
"""
import http.server
import socketserver
import urllib.request
import urllib.error
import time

PORT = 5070
PROXY_TARGET = "http://localhost:5061"

class AggressiveNoCacheHandler(http.server.SimpleHTTPRequestHandler):
    """
    HTTP handler that AGGRESSIVELY prevents caching
    """
    
    def end_headers(self):
        # NUCLEAR OPTION: Every possible no-cache header
        self.send_header('Cache-Control', 'no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0')
        self.send_header('Pragma', 'no-cache')
        self.send_header('Expires', '0')
        self.send_header('Surrogate-Control', 'no-store')
        
        # Remove ETags that enable 304 responses
        # By not sending ETag/Last-Modified, browser can't use 304
        
        # CORS headers
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS, PUT, DELETE')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type, Authorization')
        self.send_header('X-Frame-Options', 'ALLOWALL')
        self.send_header('Content-Security-Policy', 'frame-ancestors *')
        
        # Add timestamp to force unique responses
        self.send_header('X-Timestamp', str(time.time()))
        
        super().end_headers()
    
    def do_OPTIONS(self):
        self.send_response(200)
        self.end_headers()
    
    def do_GET(self):
        # Proxy API requests
        if self.path.startswith('/api/'):
            self.proxy_request('GET')
        else:
            # Serve static files with NO caching
            super().do_GET()
    
    def do_POST(self):
        if self.path.startswith('/api/'):
            self.proxy_request('POST')
        else:
            self.send_error(405, "Method Not Allowed")
    
    def proxy_request(self, method):
        """Proxy API requests to backend"""
        try:
            target_url = f"{PROXY_TARGET}{self.path}"
            print(f"🔄 Proxying {method} {self.path} -> {target_url}")
            
            headers = {'Content-Type': 'application/json'}
            
            if method == 'POST':
                content_length = int(self.headers.get('Content-Length', 0))
                post_data = self.rfile.read(content_length) if content_length > 0 else None
                req = urllib.request.Request(target_url, data=post_data, headers=headers, method='POST')
            else:
                req = urllib.request.Request(target_url, headers=headers, method='GET')
            
            with urllib.request.urlopen(req, timeout=30) as response:
                response_data = response.read()
                
                self.send_response(response.status)
                self.send_header('Content-Type', response.headers.get('Content-Type', 'application/json'))
                self.send_header('Content-Length', len(response_data))
                self.end_headers()
                self.wfile.write(response_data)
                print(f"✅ Proxied {method} {self.path} -> {response.status}")
                
        except urllib.error.HTTPError as e:
            print(f"❌ Proxy error {method} {self.path}: {e.code} {e.reason}")
            self.send_error(e.code, e.reason)
        except Exception as e:
            print(f"❌ Proxy error {method} {self.path}: {str(e)}")
            self.send_error(500, str(e))

if __name__ == "__main__":
    import os
    os.chdir('/home/user/flutter_app_tra020/build/web')
    
    with socketserver.TCPServer(("0.0.0.0", PORT), AggressiveNoCacheHandler) as httpd:
        print(f"🚀 AGGRESSIVE NO-CACHE Server running on port {PORT}")
        print(f"   - Static files: /home/user/flutter_app_tra020/build/web")
        print(f"   - API proxy: /api/* -> {PROXY_TARGET}")
        print(f"   - 🔥 ALL CACHING DISABLED 🔥")
        httpd.serve_forever()
