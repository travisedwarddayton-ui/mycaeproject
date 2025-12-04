import 'itv_data.dart';

/// Model representing CAE eligibility analysis result
class CAEResult {
  final ITVData itvData;
  final bool esElegible;
  final String razonNoElegible;
  final double valorCAEEstimado;
  final double pagoTransportista;

  CAEResult({
    required this.itvData,
    required this.esElegible,
    this.razonNoElegible = '',
    required this.valorCAEEstimado,
    required this.pagoTransportista,
  });

  String get matricula => itvData.matricula;
  String get bastidor => itvData.bastidor;
  DateTime? get fechaInspeccion => itvData.fechaInspeccion;
  int get mma => itvData.mma;
  String get tipoVehiculo => itvData.tipoVehiculo;
  String get resultado => itvData.resultado;

  @override
  String toString() {
    return 'CAEResult(matricula: $matricula, elegible: $esElegible, valor: €$valorCAEEstimado)';
  }
}
