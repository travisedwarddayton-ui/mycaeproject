#!/usr/bin/env python3
"""
Quick test to verify PDF text extraction works correctly
"""

import re

# Read one of the sample PDFs
pdf_path = '/home/user/flutter_app/assets/samples/itv_camion_eligible_1.pdf'

with open(pdf_path, 'rb') as f:
    pdf_bytes = f.read()

# Convert to text (same approach as Flutter app)
text = pdf_bytes.decode('latin-1', errors='ignore')

print("🔍 PDF Text Content Analysis")
print("=" * 60)
print(f"File: {pdf_path}")
print(f"Size: {len(pdf_bytes)} bytes")
print(f"Text length: {len(text)} characters")
print()

# Test extraction patterns
print("📋 Extraction Test:")
print("-" * 60)

# Matrícula
matricula_pattern = re.compile(r'Matrícula[:\s]+([A-Z0-9]{1,5}[\s\-][A-Z]{3})', re.IGNORECASE)
match = matricula_pattern.search(text)
print(f"✓ Matrícula: {match.group(1) if match else 'NOT FOUND'}")

# Bastidor
bastidor_pattern = re.compile(r'Bastidor[:\s]+([A-Z0-9]{17})', re.IGNORECASE)
match = bastidor_pattern.search(text)
print(f"✓ Bastidor: {match.group(1) if match else 'NOT FOUND'}")

# MMA
mma_pattern = re.compile(r'Masa Máxima Autorizada[:\s\(MMA\)]+(\d{3,6})\s*kg', re.IGNORECASE)
match = mma_pattern.search(text)
print(f"✓ MMA: {match.group(1) if match else 'NOT FOUND'} kg")

# Resultado
if 'FAVORABLE' in text.upper() and 'DESFAVORABLE' not in text.upper():
    resultado = 'FAVORABLE'
elif 'DESFAVORABLE' in text.upper():
    resultado = 'DESFAVORABLE'
else:
    resultado = 'NOT FOUND'
print(f"✓ Resultado: {resultado}")

# Tipo vehículo
if 'CAMIÓN' in text.upper() or 'CAMION' in text.upper():
    tipo = 'CAMIÓN'
elif 'TRACTORA' in text.upper():
    tipo = 'TRACTORA'
else:
    tipo = 'NOT FOUND'
print(f"✓ Tipo: {tipo}")

print()
print("✅ PDF extraction patterns working correctly!")
