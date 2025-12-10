#!/bin/bash
echo "🔧 SYNTAX FIX VALIDATION"
echo "═══════════════════════════════════════════════════"
echo ""

# Test 1: JavaScript syntax validation
echo "✓ Test 1: JavaScript Syntax"
if node -c build/web/google_auth_bridge.js 2>&1; then
  echo "  ✅ PASS - No syntax errors"
else
  echo "  ❌ FAIL - Syntax errors detected"
  exit 1
fi
echo ""

# Test 2: File is served correctly
echo "✓ Test 2: HTTP Serving"
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:5060/google_auth_bridge.js)
if [ "$HTTP_CODE" = "200" ]; then
  echo "  ✅ PASS - Script served with HTTP 200"
else
  echo "  ❌ FAIL - HTTP $HTTP_CODE"
  exit 1
fi
echo ""

# Test 3: Content-Type is correct
echo "✓ Test 3: Content-Type Header"
CONTENT_TYPE=$(curl -sI http://localhost:5060/google_auth_bridge.js | grep -i "content-type" | cut -d: -f2 | tr -d ' \r')
if [[ "$CONTENT_TYPE" == *"javascript"* ]]; then
  echo "  ✅ PASS - Content-Type: $CONTENT_TYPE"
else
  echo "  ❌ FAIL - Wrong Content-Type: $CONTENT_TYPE"
  exit 1
fi
echo ""

# Test 4: Key functions exist
echo "✓ Test 4: Key Functions Present"
FUNCTIONS_FOUND=0
grep -q "getRedirectResult:" build/web/google_auth_bridge.js && ((FUNCTIONS_FOUND++))
grep -q "signIn:" build/web/google_auth_bridge.js && ((FUNCTIONS_FOUND++))
grep -q "isAvailable:" build/web/google_auth_bridge.js && ((FUNCTIONS_FOUND++))
grep -q "processAuthState" build/web/google_auth_bridge.js && ((FUNCTIONS_FOUND++))

if [ $FUNCTIONS_FOUND -eq 4 ]; then
  echo "  ✅ PASS - All 4 key functions found"
else
  echo "  ❌ FAIL - Only $FUNCTIONS_FOUND/4 functions found"
  exit 1
fi
echo ""

# Test 5: processAuthState closing brace exists
echo "✓ Test 5: processAuthState Closing Brace"
if grep -q "// Close processAuthState function" build/web/google_auth_bridge.js; then
  echo "  ✅ PASS - Closing brace comment found"
else
  echo "  ❌ FAIL - Closing brace fix not applied"
  exit 1
fi
echo ""

echo "═══════════════════════════════════════════════════"
echo "🎉 ALL TESTS PASSED!"
echo ""
echo "Next step: Test in Brave incognito mode"
echo "Expected: google_auth_bridge.js loads without errors"
echo "Expected: Authentication completes successfully"
