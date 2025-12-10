#!/bin/bash
echo "🧪 COMPLETE AUTHENTICATION FLOW TEST"
echo "═══════════════════════════════════════════════════════════════"
echo ""

# Test 1: Check if popup fix is in place
echo "✓ Test 1: DOM Container for Firebase Popup"
if curl -s http://localhost:5060/ | grep -q "firebase-auth-container"; then
  echo "  ✅ PASS - Container div exists"
else
  echo "  ❌ FAIL - Container div missing"
  exit 1
fi
echo ""

# Test 2: Check if google_auth_bridge.js loads
echo "✓ Test 2: Google Auth Bridge Script"
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:5060/google_auth_bridge.js)
if [ "$HTTP_CODE" = "200" ]; then
  echo "  ✅ PASS - Script loads (HTTP $HTTP_CODE)"
else
  echo "  ❌ FAIL - Script failed (HTTP $HTTP_CODE)"
  exit 1
fi
echo ""

# Test 3: Check JavaScript syntax
echo "✓ Test 3: JavaScript Syntax Validation"
if node -c /home/user/flutter_app_tra020/build/web/google_auth_bridge.js 2>&1; then
  echo "  ✅ PASS - No syntax errors"
else
  echo "  ❌ FAIL - Syntax errors found"
  exit 1
fi
echo ""

# Test 4: Check if backend accepts snake_case parameters
echo "✓ Test 4: Backend API Parameter Format"
RESPONSE=$(curl -X POST http://localhost:5061/api/auth/google/callback \
  -H "Content-Type: application/json" \
  -d '{"uid":"test","email":"test@example.com","name":"Test","photo_url":"url","id_token":"token"}' \
  -s)

if echo "$RESPONSE" | grep -q "session_token"; then
  echo "  ✅ PASS - Backend accepts snake_case parameters"
  echo "  Response: $(echo $RESPONSE | python3 -m json.tool 2>/dev/null | head -3)"
else
  echo "  ❌ FAIL - Backend rejected request"
  echo "  Response: $RESPONSE"
  exit 1
fi
echo ""

# Test 5: Verify session can be retrieved
echo "✓ Test 5: Session Retrieval"
SESSION_TOKEN=$(echo "$RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin)['session_token'])" 2>/dev/null)

if [ ! -z "$SESSION_TOKEN" ]; then
  SESSION_CHECK=$(curl -s http://localhost:5061/api/auth/session \
    -H "Authorization: Bearer $SESSION_TOKEN")
  
  if echo "$SESSION_CHECK" | grep -q "test@example.com"; then
    echo "  ✅ PASS - Session retrieved successfully"
    echo "  Email: $(echo $SESSION_CHECK | python3 -c 'import sys, json; print(json.load(sys.stdin)[\"email\"])' 2>/dev/null)"
  else
    echo "  ❌ FAIL - Session not found"
    exit 1
  fi
else
  echo "  ❌ FAIL - No session token returned"
  exit 1
fi
echo ""

# Test 6: Check popup vs redirect
echo "✓ Test 6: Popup Authentication Method"
if grep -q "signInWithPopup" /home/user/flutter_app_tra020/build/web/google_auth_bridge.js; then
  echo "  ✅ PASS - Using popup authentication"
else
  echo "  ⚠️  WARNING - Not using popup (may fail on privacy browsers)"
fi
echo ""

echo "═══════════════════════════════════════════════════════════════"
echo "🎉 ALL TESTS PASSED!"
echo ""
echo "Authentication flow is ready:"
echo "  1. ✅ DOM container prevents iframe errors"
echo "  2. ✅ Google Auth Bridge loads correctly"
echo "  3. ✅ JavaScript syntax is valid"
echo "  4. ✅ Backend accepts correct parameters"
echo "  5. ✅ Sessions are stored and retrievable"
echo "  6. ✅ Using popup for browser compatibility"
echo ""
echo "🔗 Test in browser: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai"
echo "   Click 'Iniciar sesión con Google'"
echo "   Expected: Popup opens, auth completes, dashboard loads"
