/// Model representing extracted ITV inspection data
class ITVData {
  final String matricula;
  final String bastidor;
  final DateTime? fechaInspeccion;
  final DateTime? proximaITV;
  final String resultado; // FAVORABLE, DESFAVORABLE, NEGATIVA
  final int mma; // Masa Máxima Autorizada in kg
  final String tipoVehiculo;
  final bool esServicioPublico; // taxi, VTC, ambulance, school bus
  final String? nombreArchivo;

  ITVData({
    required this.matricula,
    required this.bastidor,
    this.fechaInspeccion,
    this.proximaITV,
    required this.resultado,
    required this.mma,
    required this.tipoVehiculo,
    this.esServicioPublico = false,
    this.nombreArchivo,
  });

  @override
  String toString() {
    return 'ITVData(matricula: $matricula, mma: $mma, resultado: $resultado, fecha: $fechaInspeccion)';
  }
}
