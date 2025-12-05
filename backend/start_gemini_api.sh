#!/bin/bash

# CAE Express TRA020 - Gemini PDF Extraction API Starter
# This script starts the Flask backend service for LLM-based PDF extraction

echo "=============================================================================="
echo "🤖 CAE EXPRESS TRA020 - GEMINI PDF EXTRACTION API"
echo "=============================================================================="
echo ""

# Check for API key
if [ -z "$GEMINI_API_KEY" ]; then
    echo "⚠️  GEMINI_API_KEY not set!"
    echo ""
    echo "To use Gemini LLM extraction, you need an API key:"
    echo ""
    echo "1. Go to: https://aistudio.google.com/app/apikey"
    echo "2. Create/copy your API key"
    echo "3. Run:"
    echo "   export GEMINI_API_KEY='your-api-key-here'"
    echo "   $0"
    echo ""
    echo "Or pass it directly:"
    echo "   GEMINI_API_KEY='your-key' $0"
    echo ""
    exit 1
fi

echo "✅ GEMINI_API_KEY configured"
echo ""

# Navigate to backend directory
cd "$(dirname "$0")"

# Start Flask server
echo "🚀 Starting Gemini PDF Extraction API on port 5061..."
echo ""
python3 api_server.py
