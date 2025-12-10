#!/bin/bash

echo "========================================================================"
echo "🔍 FULL AUTHENTICATION FLOW VALIDATION"
echo "========================================================================"
echo ""

# Test 1: Check both servers are running
echo "TEST 1: Server Status"
echo "--------------------"
FLUTTER_RUNNING=$(lsof -ti:5060 | wc -l)
BACKEND_RUNNING=$(lsof -ti:5061 | wc -l)

if [ "$FLUTTER_RUNNING" -gt 0 ]; then
  echo "✅ Flutter proxy server running on port 5060"
else
  echo "❌ Flutter proxy server NOT running on port 5060"
fi

if [ "$BACKEND_RUNNING" -gt 0 ]; then
  echo "✅ Backend API server running on port 5061"
else
  echo "❌ Backend API server NOT running on port 5061"
fi

echo ""

# Test 2: Check backend health
echo "TEST 2: Backend Health Check"
echo "--------------------"
HEALTH_RESPONSE=$(curl -s http://localhost:5061/health)
echo "$HEALTH_RESPONSE" | python3 -m json.tool | grep -E "(status|redis|mongodb|database)" | head -10

echo ""

# Test 3: Test proxy forwarding
echo "TEST 3: Proxy API Forwarding"
echo "--------------------"
echo "Testing: GET /api/leads/user/travisedwarddayton@gmail.com via proxy"
PROXY_RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" http://localhost:5060/api/leads/user/travisedwarddayton@gmail.com)
HTTP_CODE=$(echo "$PROXY_RESPONSE" | grep "HTTP_CODE:" | cut -d: -f2)

if [ "$HTTP_CODE" = "200" ]; then
  echo "✅ Proxy forwarding works (HTTP $HTTP_CODE)"
  echo "$PROXY_RESPONSE" | grep -v "HTTP_CODE:" | python3 -m json.tool | grep -E "(count|email)" | head -5
else
  echo "❌ Proxy forwarding failed (HTTP $HTTP_CODE)"
fi

echo ""

# Test 4: Test direct backend call
echo "TEST 4: Direct Backend API Call"
echo "--------------------"
echo "Testing: GET /api/leads/user/travisedwarddayton@gmail.com direct"
DIRECT_RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" http://localhost:5061/api/leads/user/travisedwarddayton@gmail.com)
HTTP_CODE=$(echo "$DIRECT_RESPONSE" | grep "HTTP_CODE:" | cut -d: -f2)

if [ "$HTTP_CODE" = "200" ]; then
  echo "✅ Direct backend call works (HTTP $HTTP_CODE)"
  COUNT=$(echo "$DIRECT_RESPONSE" | grep -v "HTTP_CODE:" | python3 -c "import sys, json; print(json.load(sys.stdin).get('count', 0))")
  echo "   Documents found: $COUNT"
else
  echo "❌ Direct backend call failed (HTTP $HTTP_CODE)"
fi

echo ""

# Test 5: Test CORS headers
echo "TEST 5: CORS Headers Check"
echo "--------------------"
CORS_HEADERS=$(curl -s -I http://localhost:5060/api/leads/user/test@test.com | grep -i "access-control")
if [ -n "$CORS_HEADERS" ]; then
  echo "✅ CORS headers present"
  echo "$CORS_HEADERS"
else
  echo "❌ CORS headers missing"
fi

echo ""

# Test 6: Check critical files exist
echo "TEST 6: Critical Files Check"
echo "--------------------"
FILES=(
  "build/web/index.html"
  "build/web/google_auth_bridge.js"
  "build/web/main.dart.js"
  "build/web/flutter.js"
)

for file in "${FILES[@]}"; do
  if [ -f "$file" ]; then
    echo "✅ $file exists"
  else
    echo "❌ $file missing"
  fi
done

echo ""

# Test 7: Check Firebase configuration in index.html
echo "TEST 7: Firebase Configuration"
echo "--------------------"
FIREBASE_CONFIG=$(grep -A 5 "const firebaseConfig" build/web/index.html | head -6)
if [ -n "$FIREBASE_CONFIG" ]; then
  echo "✅ Firebase config found in index.html"
  echo "$FIREBASE_CONFIG" | grep -E "(apiKey|authDomain|projectId)" | head -3
else
  echo "❌ Firebase config missing"
fi

echo ""

# Test 8: Test session creation
echo "TEST 8: Server Session Creation"
echo "--------------------"
SESSION_RESPONSE=$(curl -s -X POST http://localhost:5061/api/auth/google/callback \
  -H "Content-Type: application/json" \
  -d '{"id_token":"test","email":"test@validation.com","name":"Test User","uid":"test123"}')

SESSION_TOKEN=$(echo "$SESSION_RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin).get('session_token', 'NONE'))" 2>/dev/null)

if [ "$SESSION_TOKEN" != "NONE" ] && [ -n "$SESSION_TOKEN" ]; then
  echo "✅ Session creation works"
  echo "   Token: ${SESSION_TOKEN:0:20}..."
  
  # Test 9: Validate session
  echo ""
  echo "TEST 9: Session Validation"
  echo "--------------------"
  VALIDATE_RESPONSE=$(curl -s -H "Authorization: Bearer $SESSION_TOKEN" http://localhost:5061/api/auth/session)
  VALIDATE_EMAIL=$(echo "$VALIDATE_RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin).get('email', 'NONE'))" 2>/dev/null)
  
  if [ "$VALIDATE_EMAIL" = "test@validation.com" ]; then
    echo "✅ Session validation works"
    echo "   Email retrieved: $VALIDATE_EMAIL"
  else
    echo "❌ Session validation failed"
  fi
else
  echo "❌ Session creation failed"
fi

echo ""
echo "========================================================================"
echo "📊 VALIDATION SUMMARY"
echo "========================================================================"
echo ""
echo "Critical Components:"
echo "  [$([ "$FLUTTER_RUNNING" -gt 0 ] && echo "✅" || echo "❌")] Flutter Proxy Server (5060)"
echo "  [$([ "$BACKEND_RUNNING" -gt 0 ] && echo "✅" || echo "❌")] Backend API Server (5061)"
echo ""
echo "If any checks failed above, the authentication flow will break."
echo ""

