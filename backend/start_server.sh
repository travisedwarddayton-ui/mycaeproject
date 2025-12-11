#!/bin/bash
export GEMINI_API_KEY="REDACTED_GOOGLE_KEY"  # Paid tier API key
export GEMINI_MODEL="gemini-2.5-pro"  # Use Pro for better accuracy with large PDFs
cd /home/user/flutter_app_tra020/backend
python3 api_server.py
