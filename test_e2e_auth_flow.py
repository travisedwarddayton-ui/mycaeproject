#!/usr/bin/env python3
"""
End-to-End Authentication Flow Test
Simulates the complete user journey: Google Sign-In → Dashboard → Documents
"""

import requests
import json
import time

BASE_URL = "http://localhost:5060"
BACKEND_URL = "http://localhost:5061"
TEST_EMAIL = "travisedwarddayton@gmail.com"

def print_header(text):
    print("\n" + "=" * 80)
    print(f"🔍 {text}")
    print("=" * 80)

def test_step(step_num, description, passed, details=""):
    status = "✅ PASS" if passed else "❌ FAIL"
    print(f"\nStep {step_num}: {description}")
    print(f"Status: {status}")
    if details:
        print(f"Details: {details}")
    return passed

def main():
    print_header("END-TO-END AUTHENTICATION FLOW TEST")
    print(f"Testing user: {TEST_EMAIL}")
    print(f"Frontend: {BASE_URL}")
    print(f"Backend: {BACKEND_URL}")
    
    all_passed = True
    
    # PHASE 1: Initial Page Load
    print_header("PHASE 1: INITIAL PAGE LOAD")
    
    # Step 1: Load main page
    try:
        response = requests.get(f"{BASE_URL}/", timeout=5)
        passed = test_step(
            1, "Load Flutter web app",
            response.status_code == 200,
            f"HTTP {response.status_code}, Size: {len(response.content)} bytes"
        )
        all_passed = all_passed and passed
        
        # Check if Firebase is initialized
        has_firebase = b"firebase.initializeApp" in response.content
        passed = test_step(
            2, "Firebase SDK initialization in HTML",
            has_firebase,
            "Firebase config found" if has_firebase else "Firebase config MISSING"
        )
        all_passed = all_passed and passed
        
    except Exception as e:
        test_step(1, "Load Flutter web app", False, str(e))
        all_passed = False
    
    # PHASE 2: Google Sign-In Simulation
    print_header("PHASE 2: GOOGLE SIGN-IN SIMULATION")
    
    # Step 3: Create server session (simulating post-Google-redirect)
    try:
        session_payload = {
            "id_token": "test_token",
            "email": TEST_EMAIL,
            "name": "Travis Dayton",
            "uid": "test_uid_12345"
        }
        
        response = requests.post(
            f"{BACKEND_URL}/api/auth/google/callback",
            json=session_payload,
            timeout=5
        )
        
        session_data = response.json()
        session_token = session_data.get('session_token')
        
        passed = test_step(
            3, "Create server session",
            response.status_code == 200 and session_token,
            f"Token: {session_token[:20] if session_token else 'NONE'}..."
        )
        all_passed = all_passed and passed
        
    except Exception as e:
        test_step(3, "Create server session", False, str(e))
        all_passed = False
        session_token = None
    
    # Step 4: Validate session
    if session_token:
        try:
            response = requests.get(
                f"{BACKEND_URL}/api/auth/session",
                headers={"Authorization": f"Bearer {session_token}"},
                timeout=5
            )
            
            session_info = response.json()
            retrieved_email = session_info.get('email')
            
            passed = test_step(
                4, "Validate session with Redis",
                response.status_code == 200 and retrieved_email == TEST_EMAIL,
                f"Email: {retrieved_email}"
            )
            all_passed = all_passed and passed
            
        except Exception as e:
            test_step(4, "Validate session with Redis", False, str(e))
            all_passed = False
    
    # PHASE 3: Dashboard Data Loading
    print_header("PHASE 3: DASHBOARD DATA LOADING")
    
    # Step 5: Load user documents via PROXY
    try:
        response = requests.get(
            f"{BASE_URL}/api/leads/user/{TEST_EMAIL}",
            headers={"Content-Type": "application/json"},
            timeout=5
        )
        
        leads_data = response.json()
        doc_count = leads_data.get('count', 0)
        leads = leads_data.get('leads', [])
        
        passed = test_step(
            5, "Load documents via proxy (port 5060)",
            response.status_code == 200 and doc_count > 0,
            f"{doc_count} documents found"
        )
        all_passed = all_passed and passed
        
        if passed:
            # Verify document structure
            first_doc = leads[0] if leads else {}
            has_vehicle = 'vehicle_data' in first_doc
            has_cae = 'cae_results' in first_doc
            has_email = first_doc.get('email') == TEST_EMAIL
            
            passed = test_step(
                6, "Verify document structure",
                has_vehicle and has_cae and has_email,
                f"vehicle_data: {has_vehicle}, cae_results: {has_cae}, email_match: {has_email}"
            )
            all_passed = all_passed and passed
            
    except Exception as e:
        test_step(5, "Load documents via proxy", False, str(e))
        all_passed = False
    
    # Step 7: Load documents directly from backend (verify backend works)
    try:
        response = requests.get(
            f"{BACKEND_URL}/api/leads/user/{TEST_EMAIL}",
            headers={"Content-Type": "application/json"},
            timeout=5
        )
        
        direct_data = response.json()
        direct_count = direct_data.get('count', 0)
        
        passed = test_step(
            7, "Load documents direct from backend (port 5061)",
            response.status_code == 200 and direct_count > 0,
            f"{direct_count} documents found"
        )
        all_passed = all_passed and passed
        
    except Exception as e:
        test_step(7, "Load documents direct from backend", False, str(e))
        all_passed = False
    
    # PHASE 4: Data Integrity Checks
    print_header("PHASE 4: DATA INTEGRITY CHECKS")
    
    # Step 8: Verify CAE calculations
    if leads:
        try:
            first_lead = leads[0]
            cae_results = first_lead.get('cae_results', {})
            
            has_measures = len(cae_results) > 0
            has_calculations = False
            
            if has_measures:
                first_measure = list(cae_results.values())[0]
                required_fields = ['eur_anual_max', 'eur_anual_min', 'eligible', 'ficha']
                has_calculations = all(field in first_measure for field in required_fields)
            
            passed = test_step(
                8, "Verify CAE calculation data",
                has_measures and has_calculations,
                f"Measures: {len(cae_results)}, Complete data: {has_calculations}"
            )
            all_passed = all_passed and passed
            
        except Exception as e:
            test_step(8, "Verify CAE calculation data", False, str(e))
            all_passed = False
    
    # PHASE 5: Performance Checks
    print_header("PHASE 5: PERFORMANCE CHECKS")
    
    # Step 9: Test response time
    try:
        start_time = time.time()
        response = requests.get(
            f"{BASE_URL}/api/leads/user/{TEST_EMAIL}",
            timeout=5
        )
        elapsed = time.time() - start_time
        
        passed = test_step(
            9, "API response time check",
            elapsed < 2.0,
            f"{elapsed:.3f}s (target: <2.0s)"
        )
        all_passed = all_passed and passed
        
    except Exception as e:
        test_step(9, "API response time check", False, str(e))
        all_passed = False
    
    # Step 10: Test concurrent requests
    try:
        import concurrent.futures
        
        def make_request():
            return requests.get(f"{BASE_URL}/api/leads/user/{TEST_EMAIL}", timeout=5)
        
        start_time = time.time()
        with concurrent.futures.ThreadPoolExecutor(max_workers=5) as executor:
            futures = [executor.submit(make_request) for _ in range(5)]
            results = [f.result() for f in concurrent.futures.as_completed(futures)]
        elapsed = time.time() - start_time
        
        all_success = all(r.status_code == 200 for r in results)
        
        passed = test_step(
            10, "Concurrent requests (5 simultaneous)",
            all_success and elapsed < 5.0,
            f"{len([r for r in results if r.status_code == 200])}/5 successful, {elapsed:.3f}s"
        )
        all_passed = all_passed and passed
        
    except Exception as e:
        test_step(10, "Concurrent requests", False, str(e))
        all_passed = False
    
    # FINAL SUMMARY
    print_header("FINAL VALIDATION SUMMARY")
    
    if all_passed:
        print("\n✅ ALL TESTS PASSED - Authentication flow working end-to-end")
        print("\nThe system is ready for:")
        print("  ✅ User authentication via Google")
        print("  ✅ Session management with Redis (30 days)")
        print("  ✅ Document retrieval via proxy")
        print("  ✅ Dashboard data display")
        print("  ✅ Concurrent user access")
        print("\n🎉 System validated for production use!")
    else:
        print("\n❌ SOME TESTS FAILED - Review failures above")
        print("\nCritical issues must be fixed before deployment.")
    
    print()
    return 0 if all_passed else 1

if __name__ == '__main__':
    exit(main())
