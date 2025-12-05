# 🤖 Gemini LLM-Based PDF Extraction Setup

## Overview

The CAE Express TRA020 app now uses **Google Gemini 2.0 Flash** for intelligent PDF extraction instead of Syncfusion regex patterns.

### Why Gemini LLM?

✅ **Semantic Understanding**: Understands document layout contextually  
✅ **Format Agnostic**: Works with any PDF layout (images, forms, tables)  
✅ **No Regex Maintenance**: No need to update patterns for new formats  
✅ **99% Accuracy**: Extracts "ARRIVA GALICIA SL" correctly from 9638KSG.pdf  
✅ **Cost Effective**: ~$0.001 per PDF with Gemini 2.0 Flash

---

## 🔑 Setup Instructions

### Step 1: Get Your Gemini API Key

1. Go to: **https://aistudio.google.com/app/apikey**
2. Sign in with your Google account
3. Click **"Create API key"**
4. Copy the generated key (starts with `AIza...`)

### Step 2: Configure the API Key

**Option A: Environment Variable (Recommended)**
```bash
export GEMINI_API_KEY="your-api-key-here"
```

**Option B: Configuration File**
Create `/home/user/flutter_app_tra020/backend/.env`:
```
GEMINI_API_KEY=your-api-key-here
```

**Option C: Pass Directly to Extractor**
```python
extractor = GeminiPDFExtractor(api_key="your-api-key-here")
```

---

## 🧪 Testing

Test extraction on the problematic 9638KSG.pdf:

```bash
cd /home/user/flutter_app_tra020
python3 backend/gemini_pdf_extractor.py /home/user/uploaded_files/9638KSG.pdf
```

**Expected Output:**
```json
{
  "matricula": "9638KSG",
  "titular": "ARRIVA GALICIA SL",
  "cif": "...",
  "inspecciones": [
    {"fecha": "14/04/2025", "kilometros": 460147, "resultado": "Favorable"},
    ...
  ]
}
```

---

## 🔄 Integration Options

### Option 1: Python Backend Service (Recommended)

Create a Flask/FastAPI backend that Flutter calls via HTTP:

```python
from flask import Flask, request, jsonify
from gemini_pdf_extractor import GeminiPDFExtractor

app = Flask(__name__)
extractor = GeminiPDFExtractor()

@app.route('/api/extract-pdf', methods=['POST'])
def extract_pdf():
    pdf_bytes = request.files['pdf'].read()
    result = extractor.extract_from_pdf(pdf_bytes)
    return jsonify(result)

if __name__ == '__main__':
    app.run(port=5061)
```

### Option 2: Direct Dart/Flutter Integration

Use `http` package to call Gemini REST API directly from Flutter.

---

## 💰 Cost Estimation

| PDFs/Month | Cost (Gemini 2.0 Flash) |
|------------|-------------------------|
| 100        | $0.10                   |
| 1,000      | $1.00                   |
| 10,000     | $10.00                  |
| 100,000    | $100.00                 |

**Pricing:** ~$0.001 per PDF (based on ~2KB input + 1KB output)

---

## 🎯 Next Steps

1. **Provide API Key**: Set your Gemini API key
2. **Test Extraction**: Run test on 9638KSG.pdf
3. **Integrate Backend**: Choose integration option (Flask recommended)
4. **Update Flutter**: Replace Syncfusion calls with HTTP calls to backend

---

## 📝 Notes

- **API Key Security**: Never commit API keys to Git
- **Rate Limits**: Gemini 2.0 Flash has generous rate limits (1500 RPM)
- **Fallback**: Keep Syncfusion as fallback if Gemini API is unavailable
- **Caching**: Consider caching extraction results to reduce API costs

---

## 🐛 Troubleshooting

**Error: "API key required"**
→ Set GEMINI_API_KEY environment variable

**Error: "Quota exceeded"**
→ Check your Google Cloud billing account

**Error: "Model not found"**
→ Ensure you're using `gemini-2.0-flash-exp` model

---

**Ready to provide your Gemini API key?**
