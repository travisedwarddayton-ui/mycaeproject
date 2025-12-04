import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/cae_result.dart';

/// Widget to display CAE analysis results in a table
class ResultsTable extends StatelessWidget {
  final List<CAEResult> results;

  const ResultsTable({super.key, required this.results});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('dd/MM/yyyy');
    final currencyFormat = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 0,
    );

    return Card(
      elevation: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.table_chart,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 12),
                Text(
                  'Resultados del Análisis',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          
          // Table
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 24,
              headingRowHeight: 56,
              dataRowMaxHeight: 72,
              headingRowColor: WidgetStateProperty.all(
                theme.colorScheme.surfaceContainerHighest,
              ),
              columns: const [
                DataColumn(
                  label: Text(
                    'Matrícula',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Fecha ITV',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'MMA (kg)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: true,
                ),
                DataColumn(
                  label: Text(
                    'Tipo',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Elegible',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Detalles',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Valor CAE',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: true,
                ),
                DataColumn(
                  label: Text(
                    'Pago 90%',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: true,
                ),
              ],
              rows: results.map((result) {
                final isElegible = result.esElegible;
                
                return DataRow(
                  cells: [
                    // Matrícula
                    DataCell(
                      Text(
                        result.matricula,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    
                    // Fecha ITV
                    DataCell(
                      Text(
                        result.fechaInspeccion != null
                            ? dateFormat.format(result.fechaInspeccion!)
                            : 'N/A',
                      ),
                    ),
                    
                    // MMA
                    DataCell(
                      Text(
                        NumberFormat('#,###').format(result.mma),
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    
                    // Tipo
                    DataCell(
                      Chip(
                        label: Text(
                          result.tipoVehiculo,
                          style: const TextStyle(fontSize: 11),
                        ),
                        backgroundColor: theme.colorScheme.secondaryContainer,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    
                    // Elegible (icon)
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isElegible ? Icons.check_circle : Icons.cancel,
                            color: isElegible ? Colors.green : Colors.red,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isElegible ? 'SÍ' : 'NO',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isElegible ? Colors.green : Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // Detalles (razón si no elegible)
                    DataCell(
                      Container(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: isElegible
                            ? Row(
                                children: [
                                  Icon(
                                    Icons.check,
                                    color: Colors.green,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    'Cumple requisitos',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              )
                            : Text(
                                result.razonNoElegible,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                    ),
                    
                    // Valor CAE
                    DataCell(
                      Text(
                        isElegible ? currencyFormat.format(result.valorCAEEstimado) : '—',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isElegible ? Colors.blue.shade700 : theme.disabledColor,
                        ),
                      ),
                    ),
                    
                    // Pago transportista
                    DataCell(
                      Text(
                        isElegible ? currencyFormat.format(result.pagoTransportista) : '—',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isElegible ? Colors.green.shade700 : theme.disabledColor,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
          
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
