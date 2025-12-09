#!/bin/bash

# GCP Memorystore Redis Setup Script for CAE Express
# This script helps configure the backend to use GCP Memorystore Redis

echo "═══════════════════════════════════════════════════════════════"
echo "🔧 GCP MEMORYSTORE REDIS CONFIGURATION"
echo "═══════════════════════════════════════════════════════════════"
echo ""

# Check if Redis Python package is installed
echo "📦 Checking Redis Python package..."
pip3 show redis > /dev/null 2>&1
if [ $? -eq 0 ]; then
    echo "✅ Redis package already installed"
else
    echo "📥 Installing Redis package..."
    pip3 install redis==5.0.1
fi

echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "📋 REDIS CONNECTION INFORMATION NEEDED"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "Please provide your GCP Memorystore Redis connection details:"
echo ""
echo "1. Go to: https://console.cloud.google.com/memorystore/redis/instances"
echo "2. Click on your Redis instance: 'cae-auth-sessions'"
echo "3. Find the 'Primary Endpoint' (example: 10.123.45.67:6379)"
echo ""

read -p "Enter Redis Host IP (e.g., 10.123.45.67): " REDIS_HOST
read -p "Enter Redis Port (default 6379): " REDIS_PORT
REDIS_PORT=${REDIS_PORT:-6379}

read -p "Does your Redis instance have AUTH enabled? (y/n): " HAS_AUTH
if [ "$HAS_AUTH" = "y" ]; then
    read -sp "Enter Redis Password: " REDIS_PASSWORD
    echo ""
else
    REDIS_PASSWORD=""
fi

echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "💾 SAVING CONFIGURATION"
echo "═══════════════════════════════════════════════════════════════"

# Create or update .env file
cat > .env << EOF
# GCP Memorystore Redis Configuration
REDIS_HOST=$REDIS_HOST
REDIS_PORT=$REDIS_PORT
REDIS_PASSWORD=REDACTED_REDIS_CRED
REDIS_DB=0

# Gemini API Key
GEMINI_API_KEY=${GEMINI_API_KEY}
EOF

echo "✅ Configuration saved to .env file"
echo ""

# Test Redis connection
echo "═══════════════════════════════════════════════════════════════"
echo "🧪 TESTING REDIS CONNECTION"
echo "═══════════════════════════════════════════════════════════════"

python3 << PYTHON_TEST
import redis
import sys

try:
    client = redis.Redis(
        host='$REDIS_HOST',
        port=$REDIS_PORT,
        password='REDACTED_REDIS_CRED' if 'REDACTED_REDIS_CRED' else None,
        db=0,
        socket_connect_timeout=5
    )
    client.ping()
    print("✅ Redis connection successful!")
    print(f"   Host: $REDIS_HOST:$REDIS_PORT")
    print(f"   Status: Connected")
    sys.exit(0)
except Exception as e:
    print(f"❌ Redis connection failed!")
    print(f"   Error: {e}")
    print("")
    print("Possible issues:")
    print("1. Redis instance not fully provisioned yet (wait 5-10 min)")
    print("2. Network connectivity issue")
    print("3. Incorrect host/port/password")
    print("4. Firewall rules blocking connection")
    sys.exit(1)
PYTHON_TEST

if [ $? -eq 0 ]; then
    echo ""
    echo "═══════════════════════════════════════════════════════════════"
    echo "✅ SETUP COMPLETE!"
    echo "═══════════════════════════════════════════════════════════════"
    echo ""
    echo "Your backend is now configured to use GCP Memorystore Redis."
    echo ""
    echo "To start the backend with Redis:"
    echo "  cd /home/user/flutter_app_tra020/backend"
    echo "  source .env"
    echo "  python3 api_server.py"
    echo ""
else
    echo ""
    echo "═══════════════════════════════════════════════════════════════"
    echo "⚠️  SETUP INCOMPLETE"
    echo "═══════════════════════════════════════════════════════════════"
    echo ""
    echo "Redis connection test failed. Please check:"
    echo "1. Redis instance is fully provisioned (check GCP Console)"
    echo "2. Network connectivity from this machine to Redis"
    echo "3. Correct host, port, and password"
fi
