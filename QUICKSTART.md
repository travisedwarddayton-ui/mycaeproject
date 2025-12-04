# CAE Express Web - Quick Start Guide

## 🚀 Instant Demo

**Live App**: https://5060-ix1b0i3iii1s5hzx8rei9-8f57ffe2.sandbox.novita.ai

### Try it in 3 clicks:

1. **Open the app** (link above)
2. **Click "Cargar PDFs de ejemplo (demo)"**
3. **See instant results** for 8 vehicles with full analysis

---

## 📊 What You'll See

### Summary Dashboard
```
Total Vehículos:     8
Elegibles:          5 ✓
No Elegibles:       3 ✗

Tu flota puede generar 5 CAE este año
→ Hasta 1.269 € netos
```

### Results Table

| Vehicle | Type | MMA | Status | Reason | Value | Payout |
|---------|------|-----|--------|--------|-------|--------|
| 7854 KLM | CAMIÓN | 25,000 kg | ✓ | Cumple requisitos | €280 | €252 |
| 3421 FGH | TRACTORA | 18,500 kg | ✓ | Cumple requisitos | €280 | €252 |
| 9012 BJK | AUTOBÚS | 18,000 kg | ✓ | Cumple requisitos | €280 | €252 |
| R-5678-BBB | REMOLQUE | 24,000 kg | ✓ | Cumple requisitos | €280 | €252 |
| **4567 MNP** | **TAXI** | **1,800 kg** | ✓ | Cumple requisitos | €220 | €198 |
| 6789 XYZ | CAMIÓN | 26,000 kg | ✗ | ITV DESFAVORABLE | - | - |
| 2345 ABC | TRACTORA | 19,000 kg | ✗ | ITV > 13 meses | - | - |
| 8901 DEF | FURGONETA | 3,200 kg | ✗ | MMA ≤ 3.500 kg | - | - |

---

## 🎯 Key Features to Test

### 1. Eligibility Rules Panel
- Click **"¿Cómo calculamos la elegibilidad?"**
- See complete 2025-2026 CAE rules
- Understand MMA requirements
- Learn about special cases (taxis)

### 2. Export Functionality
- Click **PDF icon** (top-right) → Download professional report
- Click **CSV icon** → Export spreadsheet

### 3. Dark Mode
- Click **theme toggle** (top-right)
- Switch between light/dark themes

### 4. Responsive Design
- Resize browser window
- Test on mobile (Chrome DevTools)

---

## 💡 Understanding the Results

### ✅ Eligible Vehicles (5)

**Why they qualify:**

1. **Heavy Trucks/Trailers** (4 vehicles)
   - MMA > 12,000 kg → €280 CAE
   - FAVORABLE result
   - ITV within 13 months

2. **Taxi** (1 vehicle) ⭐ **Special Case**
   - MMA only 1,800 kg (≤ 3,500 kg)
   - BUT: Servicio público (taxi)
   - Gets €220 CAE despite low MMA
   - **This is the key demo point!**

### ❌ Not Eligible Vehicles (3)

**Why they don't qualify:**

1. **6789 XYZ**: DESFAVORABLE result
   - Even though MMA = 26,000 kg (heavy)
   - ITV result must be FAVORABLE

2. **2345 ABC**: ITV too old (15 months)
   - FAVORABLE result ✓
   - MMA = 19,000 kg ✓
   - BUT: Inspection 450 days ago (> 13 months limit)

3. **8901 DEF**: Too light, not taxi
   - MMA = 3,200 kg (≤ 3,500 kg)
   - NOT a taxi/VTC/servicio público
   - Light vehicles need special service status

---

## 🔍 Testing Scenarios

### Scenario 1: Heavy Fleet
**Expected**: Most heavy vehicles (>3,500 kg) with FAVORABLE ITV are eligible

### Scenario 2: Light Vehicles
**Expected**: Only taxis/VTC/ambulances/buses qualify

### Scenario 3: ITV Age
**Expected**: Only inspections within last 13 months (395 days) count

### Scenario 4: Result Status
**Expected**: Only FAVORABLE results generate CAE

---

## 🎨 UI/UX Highlights

### Material Design 3
- Modern color scheme
- Smooth animations
- Clear typography
- Accessibility features

### Color Coding
- 🟢 **Green**: Eligible vehicles, positive actions
- 🔴 **Red**: Ineligible vehicles, errors
- 🔵 **Blue**: CAE values, information
- 🟠 **Orange**: Warnings, attention needed

### Responsive Layout
- **Desktop**: Full table view, side-by-side cards
- **Mobile**: Stacked layout, horizontal scroll

---

## 📱 Mobile Testing

### Chrome DevTools
1. Press **F12**
2. Click **device toolbar** (phone icon)
3. Select device: **iPhone 14 Pro** or **Pixel 7**
4. Test all features

### Expected Mobile UX
- ✓ Touch-friendly buttons
- ✓ Horizontal scroll table
- ✓ Stacked summary cards
- ✓ Expandable rules panel

---

## 🔧 Local Development

### Run in Chrome
```bash
cd /home/user/flutter_app
flutter pub get
flutter run -d chrome
```

### Build Production
```bash
flutter build web --release
python3 -m http.server 5060 --directory build/web
```

---

## 📋 5-Minute Test Checklist

- [ ] Open app in browser
- [ ] Click "Cargar PDFs de ejemplo"
- [ ] Verify 8 vehicles analyzed
- [ ] Check 5 eligible, 3 not eligible
- [ ] Verify taxi (1,800 kg) is eligible
- [ ] Expand eligibility rules panel
- [ ] Export to PDF
- [ ] Export to CSV
- [ ] Toggle dark mode
- [ ] Test mobile responsive (F12)

---

## ❓ FAQs

**Q: Why is the taxi eligible with only 1,800 kg MMA?**
A: Special exception! Taxis/VTC/servicio público vehicles are eligible regardless of MMA.

**Q: Can I upload my own ITV PDFs?**
A: The demo uses mock data. For production, integrate proper PDF library (see README).

**Q: What's the 90% payout?**
A: Carriers receive 90% of CAE value. 10% covers management/processing fees.

**Q: Why 13 months limit?**
A: Official CAE 2025-2026 regulation requirement for inspection freshness.

**Q: What if I have multiple ITVs for same vehicle?**
A: The system detects duplicates and only counts one CAE per vehicle per year.

---

## 🎓 Next Steps

1. ✅ **Test demo** (you are here!)
2. 📖 **Read README.md** for full documentation
3. 🔧 **Review DELIVERY_SUMMARY.md** for technical details
4. 🚀 **Deploy to production** (see README for hosting options)
5. 📊 **Integrate real ITV PDFs** (upgrade PDF extraction)

---

## 🆘 Troubleshooting

### App not loading?
- Check URL is correct
- Try hard refresh (Ctrl+Shift+R)
- Clear browser cache

### Demo button not working?
- Check browser console (F12)
- Ensure JavaScript enabled
- Try different browser

### Export not downloading?
- Check browser pop-up blocker
- Ensure downloads allowed
- Try Chrome/Edge instead of Safari

---

## 📞 Support

**Technical Documentation**: README.md (500+ lines)  
**Delivery Summary**: DELIVERY_SUMMARY.md  
**This Guide**: QUICKSTART.md

---

**🎉 Enjoy testing the CAE Express Web MVP!**

Built with ❤️ using Flutter 3.35.4 | Material Design 3 | Zero Backend
