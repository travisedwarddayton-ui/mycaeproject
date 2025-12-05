#!/bin/bash

# Quick test script for 9638KSG.pdf extraction

echo "=============================================================================="
echo "🧪 TESTING GEMINI EXTRACTION ON 9638KSG.PDF"
echo "=============================================================================="
echo ""

# Check for API key
if [ -z "$GEMINI_API_KEY" ]; then
    echo "❌ GEMINI_API_KEY not set!"
    echo ""
    echo "Usage:"
    echo "  export GEMINI_API_KEY='your-api-key'"
    echo "  $0"
    echo ""
    echo "Or:"
    echo "  GEMINI_API_KEY='your-api-key' $0"
    echo ""
    exit 1
fi

echo "✅ API Key configured"
echo ""

# Navigate to backend directory
cd "$(dirname "$0")"

# Run extraction
echo "🤖 Extracting data from 9638KSG.pdf using Gemini LLM..."
echo ""
python3 gemini_pdf_extractor.py /home/user/uploaded_files/9638KSG.pdf

echo ""
echo "=============================================================================="
echo "✅ TEST COMPLETE"
echo "=============================================================================="
echo ""
echo "Expected fields:"
echo "  ✓ matricula: '9638KSG'"
echo "  ✓ titular: 'ARRIVA GALICIA SL'  ← KEY TEST"
echo "  ✓ inspecciones: 13+ records"
echo ""
echo "If you see 'ARRIVA GALICIA SL' above, the LLM extraction is working! 🎉"
echo ""
