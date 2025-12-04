import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Widget displaying summary statistics
class SummaryCard extends StatelessWidget {
  final int totalVehiculos;
  final int totalElegibles;
  final double totalValorCAE;
  final double totalPago;

  const SummaryCard({
    super.key,
    required this.totalVehiculos,
    required this.totalElegibles,
    required this.totalValorCAE,
    required this.totalPago,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 0,
    );

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.analytics,
                  size: 32,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Text(
                  'Resumen de tu Flota',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 24),
            
            // Stats grid
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 600;
                
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    _StatItem(
                      icon: Icons.list_alt,
                      label: 'Total Vehículos',
                      value: totalVehiculos.toString(),
                      color: Colors.blue,
                      flex: isWide ? 1 : null,
                    ),
                    _StatItem(
                      icon: Icons.check_circle,
                      label: 'Elegibles',
                      value: totalElegibles.toString(),
                      color: Colors.green,
                      flex: isWide ? 1 : null,
                    ),
                    _StatItem(
                      icon: Icons.cancel,
                      label: 'No Elegibles',
                      value: (totalVehiculos - totalElegibles).toString(),
                      color: Colors.red,
                      flex: isWide ? 1 : null,
                    ),
                  ],
                );
              },
            ),
            
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 24),
            
            // Financial summary
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primaryContainer,
                    theme.colorScheme.secondaryContainer,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.monetization_on,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Potencial Económico',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  _FinancialRow(
                    label: 'Tu flota puede generar',
                    value: '$totalElegibles CAE',
                    isTotal: false,
                  ),
                  const SizedBox(height: 8),
                  
                  _FinancialRow(
                    label: 'Valor total estimado',
                    value: currencyFormat.format(totalValorCAE),
                    isTotal: false,
                  ),
                  
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white24),
                  const SizedBox(height: 12),
                  
                  _FinancialRow(
                    label: 'Pago neto al transportista (90%)',
                    value: currencyFormat.format(totalPago),
                    isTotal: true,
                  ),
                  
                  const SizedBox(height: 16),
                  
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Hasta ${currencyFormat.format(totalPago)} netos este año',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final int? flex;

  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.flex,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    final child = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
    
    if (flex != null) {
      return Expanded(flex: flex!, child: child);
    }
    return SizedBox(width: 180, child: child);
  }
}

class _FinancialRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isTotal;

  const _FinancialRow({
    required this.label,
    required this.value,
    this.isTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isTotal ? 18 : 14,
            fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            color: Colors.white,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isTotal ? 24 : 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
