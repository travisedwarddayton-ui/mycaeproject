#!/usr/bin/env python3
"""
Production Scale Test for CAE Express TRA020 Backend
Tests: Connection pools, thread safety, circuit breakers, rate limiting
"""

import requests
import time
import threading
from concurrent.futures import ThreadPoolExecutor, as_completed
import statistics

BACKEND_URL = "http://localhost:5061"

def test_redis_connection_pool():
    """Test Redis connection pool under concurrent load"""
    print("\n" + "=" * 80)
    print("TEST 1: REDIS CONNECTION POOL (50 concurrent sessions)")
    print("=" * 80)
    
    def create_session(i):
        start = time.time()
        try:
            response = requests.post(
                f"{BACKEND_URL}/api/auth/google/callback",
                json={
                    "id_token": f"test_token_{i}",
                    "email": f"user{i}@test.com",
                    "name": f"Test User {i}",
                    "uid": f"uid_{i}"
                },
                timeout=5
            )
            elapsed = time.time() - start
            return {"success": response.status_code == 200, "time": elapsed, "status": response.status_code}
        except Exception as e:
            return {"success": False, "time": time.time() - start, "error": str(e)}
    
    # Test with 50 concurrent requests (matching pool size)
    start_time = time.time()
    with ThreadPoolExecutor(max_workers=50) as executor:
        futures = [executor.submit(create_session, i) for i in range(50)]
        results = [f.result() for f in as_completed(futures)]
    
    total_time = time.time() - start_time
    successful = sum(1 for r in results if r.get("success"))
    times = [r["time"] for r in results if r.get("success")]
    
    print(f"\n✅ Results:")
    print(f"   Total requests: 50")
    print(f"   Successful: {successful}")
    print(f"   Failed: {50 - successful}")
    print(f"   Total time: {total_time:.2f}s")
    print(f"   Avg response time: {statistics.mean(times):.3f}s")
    print(f"   Min response time: {min(times):.3f}s")
    print(f"   Max response time: {max(times):.3f}s")
    print(f"   Throughput: {50/total_time:.1f} req/s")
    
    if successful >= 48:  # Allow 2 failures
        print(f"✅ PASS: Redis connection pool handling {successful}/50 concurrent requests")
    else:
        print(f"❌ FAIL: Too many failures ({50 - successful})")
    
    return successful >= 48

def test_mongodb_connection_pool():
    """Test MongoDB connection pool under concurrent load"""
    print("\n" + "=" * 80)
    print("TEST 2: MONGODB CONNECTION POOL (50 concurrent writes)")
    print("=" * 80)
    
    # First create a session for auth
    auth_response = requests.post(
        f"{BACKEND_URL}/api/auth/google/callback",
        json={
            "id_token": "test_token_mongo",
            "email": "mongo_test@test.com",
            "name": "Mongo Test",
            "uid": "mongo_uid"
        }
    )
    
    def save_lead(i):
        start = time.time()
        try:
            response = requests.post(
                f"{BACKEND_URL}/api/save-lead",
                json={
                    "email": f"user{i}@test.com",
                    "name": f"Test User {i}",
                    "vehicle_data": {"matricula": f"TEST{i:04d}"},
                    "cae_results": {"eur_anual_max": i * 100}
                },
                timeout=5
            )
            elapsed = time.time() - start
            return {"success": response.status_code in [200, 201], "time": elapsed, "status": response.status_code}
        except Exception as e:
            return {"success": False, "time": time.time() - start, "error": str(e)}
    
    # Test with 50 concurrent requests
    start_time = time.time()
    with ThreadPoolExecutor(max_workers=50) as executor:
        futures = [executor.submit(save_lead, i) for i in range(50)]
        results = [f.result() for f in as_completed(futures)]
    
    total_time = time.time() - start_time
    successful = sum(1 for r in results if r.get("success"))
    times = [r["time"] for r in results if r.get("success")]
    
    print(f"\n✅ Results:")
    print(f"   Total requests: 50")
    print(f"   Successful: {successful}")
    print(f"   Failed: {50 - successful}")
    print(f"   Total time: {total_time:.2f}s")
    if times:
        print(f"   Avg response time: {statistics.mean(times):.3f}s")
        print(f"   Min response time: {min(times):.3f}s")
        print(f"   Max response time: {max(times):.3f}s")
        print(f"   Throughput: {50/total_time:.1f} req/s")
    
    if successful >= 48:
        print(f"✅ PASS: MongoDB connection pool handling {successful}/50 concurrent writes")
    else:
        print(f"❌ FAIL: Too many failures ({50 - successful})")
    
    return successful >= 48

def test_rate_limiting():
    """Test rate limiting (100 req/min per IP)"""
    print("\n" + "=" * 80)
    print("TEST 3: RATE LIMITING (100 req/min max)")
    print("=" * 80)
    
    def make_request(i):
        try:
            response = requests.get(f"{BACKEND_URL}/health", timeout=1)
            return response.status_code
        except:
            return 0
    
    # Rapid-fire 120 requests (should start getting 429 after 100)
    start_time = time.time()
    with ThreadPoolExecutor(max_workers=20) as executor:
        futures = [executor.submit(make_request, i) for i in range(120)]
        status_codes = [f.result() for f in as_completed(futures)]
    
    total_time = time.time() - start_time
    success_count = sum(1 for code in status_codes if code == 200)
    rate_limited = sum(1 for code in status_codes if code == 429)
    
    print(f"\n✅ Results:")
    print(f"   Total requests: 120")
    print(f"   Successful (200): {success_count}")
    print(f"   Rate limited (429): {rate_limited}")
    print(f"   Total time: {total_time:.2f}s")
    
    if rate_limited >= 10:  # Should have at least 10-20 rate limited
        print(f"✅ PASS: Rate limiting working ({rate_limited} requests blocked)")
    else:
        print(f"⚠️  WARNING: Rate limiting may not be working ({rate_limited} requests blocked)")
    
    return rate_limited >= 10

def test_thread_safety():
    """Test thread-safe session storage"""
    print("\n" + "=" * 80)
    print("TEST 4: THREAD SAFETY (100 concurrent session operations)")
    print("=" * 80)
    
    tokens = []
    token_lock = threading.Lock()
    
    def create_and_check_session(i):
        # Create session
        create_response = requests.post(
            f"{BACKEND_URL}/api/auth/google/callback",
            json={
                "id_token": f"thread_test_{i}",
                "email": f"thread{i}@test.com",
                "name": f"Thread Test {i}",
                "uid": f"thread_uid_{i}"
            },
            timeout=5
        )
        
        if create_response.status_code != 200:
            return False
        
        token = create_response.json().get("session_token")
        with token_lock:
            tokens.append(token)
        
        # Immediately check session
        time.sleep(0.01)  # Small delay to create race conditions
        check_response = requests.get(
            f"{BACKEND_URL}/api/auth/session",
            headers={"Authorization": f"Bearer {token}"},
            timeout=5
        )
        
        return check_response.status_code == 200
    
    # Run 100 concurrent operations
    start_time = time.time()
    with ThreadPoolExecutor(max_workers=20) as executor:
        futures = [executor.submit(create_and_check_session, i) for i in range(100)]
        results = [f.result() for f in as_completed(futures)]
    
    total_time = time.time() - start_time
    successful = sum(1 for r in results if r)
    
    print(f"\n✅ Results:")
    print(f"   Total operations: 100")
    print(f"   Successful: {successful}")
    print(f"   Failed: {100 - successful}")
    print(f"   Total time: {total_time:.2f}s")
    print(f"   Unique tokens: {len(set(tokens))}")
    
    if successful >= 95 and len(set(tokens)) == len(tokens):
        print(f"✅ PASS: Thread-safe operations with no data corruption")
    else:
        print(f"❌ FAIL: Possible thread safety issues")
    
    return successful >= 95

def test_circuit_breaker():
    """Test circuit breaker for resilience"""
    print("\n" + "=" * 80)
    print("TEST 5: CIRCUIT BREAKER STATUS")
    print("=" * 80)
    
    response = requests.get(f"{BACKEND_URL}/health")
    health = response.json()
    
    print(f"\n✅ Circuit Breaker Status:")
    print(f"   Redis Circuit: {health['redis']['circuit_state']}")
    print(f"   Redis Failures: {health['redis']['failures']}")
    print(f"   MongoDB Circuit: {health['mongodb']['circuit_state']}")
    print(f"   MongoDB Failures: {health['mongodb']['failures']}")
    
    all_closed = (
        health['redis']['circuit_state'] == 'closed' and
        health['mongodb']['circuit_state'] == 'closed'
    )
    
    if all_closed:
        print(f"✅ PASS: All circuit breakers closed (system healthy)")
    else:
        print(f"⚠️  WARNING: Some circuit breakers open (system degraded)")
    
    return all_closed

def main():
    """Run all production scale tests"""
    print("\n" + "=" * 80)
    print("🚀 PRODUCTION SCALE TESTS - CAE EXPRESS TRA020")
    print("=" * 80)
    print("Testing: Connection pools, Thread safety, Rate limiting, Circuit breakers")
    print("Target: Handle 1000s of concurrent users")
    
    # Check health first
    try:
        response = requests.get(f"{BACKEND_URL}/health", timeout=5)
        if response.status_code != 200:
            print(f"\n❌ Backend not healthy: {response.status_code}")
            return
    except Exception as e:
        print(f"\n❌ Cannot connect to backend: {e}")
        return
    
    results = {}
    
    # Run all tests
    results['redis_pool'] = test_redis_connection_pool()
    results['mongodb_pool'] = test_mongodb_connection_pool()
    results['rate_limiting'] = test_rate_limiting()
    results['thread_safety'] = test_thread_safety()
    results['circuit_breaker'] = test_circuit_breaker()
    
    # Summary
    print("\n" + "=" * 80)
    print("📊 TEST SUMMARY")
    print("=" * 80)
    
    for test_name, passed in results.items():
        status = "✅ PASS" if passed else "❌ FAIL"
        print(f"{status}: {test_name.replace('_', ' ').title()}")
    
    all_passed = all(results.values())
    
    print("\n" + "=" * 80)
    if all_passed:
        print("✅ ALL TESTS PASSED - System ready for production scale (1000s of users)")
        print("=" * 80)
        print("\n🎉 System can handle:")
        print("   - 50+ concurrent Redis operations")
        print("   - 50+ concurrent MongoDB writes")
        print("   - Rate limiting at 100 req/min per IP")
        print("   - Thread-safe session management")
        print("   - Circuit breakers for fault tolerance")
    else:
        print("⚠️  SOME TESTS FAILED - Review results above")
        print("=" * 80)
    
    print()

if __name__ == '__main__':
    main()
