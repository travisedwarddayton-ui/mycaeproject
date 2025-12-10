#!/usr/bin/env python3
"""
Test if Redis session is created BEFORE user data is returned
"""
import time
import requests

BACKEND = "http://localhost:5061"
TEST_EMAIL = "timing_test@test.com"

print("=" * 80)
print("🕒 TESTING REDIS SESSION TIMING")
print("=" * 80)

# Step 1: Create session (simulating the fetch call from JavaScript)
print("\n1️⃣ Creating server session (like JavaScript does)...")
start = time.time()

session_response = requests.post(
    f"{BACKEND}/api/auth/google/callback",
    json={
        "id_token": "test",
        "email": TEST_EMAIL,
        "name": "Timing Test",
        "uid": "test123"
    }
)

session_create_time = time.time() - start
print(f"   ✅ Session created in {session_create_time*1000:.1f}ms")

if session_response.status_code != 200:
    print(f"   ❌ Failed: HTTP {session_response.status_code}")
    exit(1)

session_data = session_response.json()
token = session_data.get('session_token')

if not token:
    print("   ❌ No token returned!")
    exit(1)

print(f"   Token: {token[:20]}...")

# Step 2: IMMEDIATELY validate session (simulating what Flutter does)
print("\n2️⃣ Validating session IMMEDIATELY (like Flutter does)...")
print("   (This tests if Redis write completed before response)")

start = time.time()
validate_response = requests.get(
    f"{BACKEND}/api/auth/session",
    headers={"Authorization": f"Bearer {token}"}
)
validate_time = time.time() - start

if validate_response.status_code == 200:
    validate_data = validate_response.json()
    retrieved_email = validate_data.get('email')
    
    if retrieved_email == TEST_EMAIL:
        print(f"   ✅ Session validated in {validate_time*1000:.1f}ms")
        print(f"   ✅ Email retrieved: {retrieved_email}")
        print("\n" + "=" * 80)
        print("✅ TIMING TEST PASSED")
        print("=" * 80)
        print(f"\nTotal time: {(session_create_time + validate_time)*1000:.1f}ms")
        print(f"  - Session creation: {session_create_time*1000:.1f}ms")
        print(f"  - Session validation: {validate_time*1000:.1f}ms")
        print("\n🎉 Redis session IS stored BEFORE response is returned!")
        print("   This means authentication flow is working correctly.")
    else:
        print(f"   ❌ Email mismatch: expected {TEST_EMAIL}, got {retrieved_email}")
        exit(1)
else:
    print(f"   ❌ Validation failed: HTTP {validate_response.status_code}")
    print(f"   Response: {validate_response.text}")
    print("\n" + "=" * 80)
    print("❌ TIMING TEST FAILED")
    print("=" * 80)
    print("\n⚠️  Redis session NOT found immediately after creation!")
    print("   This means there's a race condition.")
    exit(1)

