// cae_calculator.dart

class CaeResult {
  final bool eligible;
  final int cae;
  final int eurMin;
  final int eurMax;
  final String ficha;
  final String notes;

  CaeResult({
    required this.eligible,
    required this.cae,
    required this.eurMin,
    required this.eurMax,
    required this.ficha,
    required this.notes,
  });
}

class CaeCalculator {
  // Precio real del mercado CAE (diciembre 2025)
  static const double priceMin = 58.0;
  static const double priceMax = 72.0;

  // Datos oficiales BOE-A-2024-23732 (Anexo II y III)
  static final Map<String, Map<String, dynamic>> _tra050 = {
    "M1_TURISMO": {"L": 13073, "CVA": 6.99, "CVN": 17.92, "lifetime": 8, "f": 10.0},
    "N1_FURGONETA": {"L": 15815, "CVA": 6.515, "CVN": 20.84, "lifetime": 6, "f": 10.0},
    "N2_CAMION": {"L": 53508, "CVA": 19.0, "CVN": 47.71, "lifetime": 7, "f": 10.0},
    "N3_RIGIDO": {"L": 81200, "CVA": 35.0, "CVN": 118.53, "lifetime": 8, "f": 10.0},
    "N3_TRACTORA": {"L": 110000, "CVA": 35.0, "CVN": 118.53, "lifetime": 7, "f": 10.0},
    "M3_URBANO": {"L": 46607, "CVA": 21.0, "CVN": 86.70, "lifetime": 12, "f": 10.0},
    "M3_INTERURBANO": {"L": 65000, "CVA": 23.0, "CVN": 93.35, "lifetime": 12, "f": 10.0},
    "M3_AUTOCAR": {"L": 95000, "CVA": 25.0, "CVN": 100.0, "lifetime": 12, "f": 10.0},
  };

  static String _classifyVehicle(String tipo, String? servicio, int? masaMaxima) {
    final tipoLower = tipo.toLowerCase();
    final servicioLower = (servicio ?? "").toLowerCase();

    if (tipoLower.contains("autobús") || tipoLower.contains("autobus")) {
      if ((masaMaxima ?? 0) > 15000 || servicioLower.contains("urbano") || servicioLower.contains("especificar"))
        return "M3_URBANO";
      if (servicioLower.contains("articulado"))
        return "M3_INTERURBANO";
      return "M3_AUTOCAR";
    }

    if (tipoLower.contains("camión") || tipoLower.contains("frigorífico") || tipoLower.contains("furgón")) {
      if ((masaMaxima ?? 0) > 12000)
        return masaMaxima! > 20000 ? "N3_TRACTORA" : "N3_RIGIDO";
      return "N2_CAMION";
    }

    if (tipoLower.contains("furgoneta") || (masaMaxima != null && masaMaxima <= 3500))
      return "N1_FURGONETA";

    if (tipoLower.contains("turismo") || tipoLower.contains("taxi") || tipoLower.contains("vtc"))
      return "M1_TURISMO";

    return "UNKNOWN";
  }

  static CaeResult calculateTra050(String tipo, String? servicio, int? masaMaxima) {
    final category = _classifyVehicle(tipo, servicio, masaMaxima);
    
    if (!_tra050.containsKey(category)) {
      return CaeResult(eligible: false, cae: 0, eurMin: 0, eurMax: 0, ficha: "", notes: "Tipo no elegible para TRA050");
    }

    final data = _tra050[category]!;
    final baselineAnnualKwh = (data["CVA"] / 100) * data["L"] * data["f"];
    final newAnnualKwh = (data["CVN"] / 100) * data["L"];
    final annualCae = baselineAnnualKwh - newAnnualKwh;
    final totalCae = annualCae * data["lifetime"] * 0.95 * 1.1; // adición + permanencia

    final caeRounded = totalCae.round();
    return CaeResult(
      eligible: true,
      cae: caeRounded,
      eurMin: (caeRounded * priceMin).round(),
      eurMax: (caeRounded * priceMax).round(),
      ficha: "TRA050 - Renovación con vehículo eléctrico puro",
      notes: "Km estándar: ${data["L"]} km/año | Vida útil: ${data["lifetime"]} años",
    );
  }

  // Upgrades (para vehículos nuevos o que no quieren achatarrar)
  static CaeResult calculateUpgrades(double annualKmActual) {
    if (annualKmActual < 5000) {
      return CaeResult(eligible: false, cae: 0, eurMin: 0, eurMax: 0, ficha: "", notes: "Bajo uso real (<5k km/año)");
    }

    const dieselLper100km = 28.0;
    final litersYear = (annualKmActual / 100) * dieselLper100km;
    final kwhYear = litersYear * 10.0;
    final savingPercent = 0.09; // 9% stack realista (neumáticos + telemática + formación)
    final caeYear = kwhYear * savingPercent;

    final caeRounded = caeYear.round();
    return CaeResult(
      eligible: true,
      cae: caeRounded,
      eurMin: (caeRounded * priceMin).round(),
      eurMax: (caeRounded * priceMax).round(),
      ficha: "TRA010 + TRA020 (neumáticos + telemática)",
      notes: "Basado en tus ${annualKmActual.round()} km/año reales",
    );
  }

  // Función principal que usas en tu app
  static Map<String, dynamic> calculateFromDgt({
    required String tipoVehiculo,
    required String? servicio,
    required int? masaMaxima,
    required double annualKmActual,
  }) {
    final tra050 = calculateTra050(tipoVehiculo, servicio, masaMaxima);
    final upgrades = annualKmActual > 0 ? calculateUpgrades(annualKmActual) : null;

    return {
      "matricula": "CAE Calculation",
      "categoria_detectada": _classifyVehicle(tipoVehiculo, servicio, masaMaxima),
      "renovacion_electrica": {
        "elegible": tra050.eligible,
        "cae_total": tra050.cae,
        "euros_min": tra050.eurMin,
        "euros_max": tra050.eurMax,
        "ficha": tra050.ficha,
        "notas": tra050.notes,
      },
      if (upgrades != null)
        "solo_mejoras": {
          "cae_anual": upgrades.cae,
          "euros_anual_min": upgrades.eurMin,
          "euros_anual_max": upgrades.eurMax,
          "ficha": upgrades.ficha,
        },
      "source": "BOE-A-2024-23732 | MITECO 2025 | Precio CAE: €58–€72 (mercado dic 2025)",
    };
  }
}
