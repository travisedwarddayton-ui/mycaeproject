import 'package:flutter/material.dart';

/// Expandable panel showing CAE eligibility rules
class EligibilityRulesPanel extends StatefulWidget {
  const EligibilityRulesPanel({super.key});

  @override
  State<EligibilityRulesPanel> createState() => _EligibilityRulesPanelState();
}

class _EligibilityRulesPanelState extends State<EligibilityRulesPanel> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 1,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Icon(
            Icons.help_outline,
            color: theme.colorScheme.primary,
          ),
          title: Text(
            '¿Cómo calculamos la elegibilidad CAE 2025-2026?',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            _isExpanded ? 'Ocultar detalles' : 'Ver reglas completas',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          initiallyExpanded: _isExpanded,
          onExpansionChanged: (expanded) {
            setState(() => _isExpanded = expanded);
          },
          children: [
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildRuleSection(
                    icon: Icons.check_circle,
                    color: Colors.green,
                    title: '✓ RESULTADO FAVORABLE',
                    description:
                        'La ITV debe tener dictamen "FAVORABLE". Resultados "DESFAVORABLE" o "NEGATIVA" no son elegibles.',
                  ),
                  
                  const SizedBox(height: 16),
                  
                  _buildRuleSection(
                    icon: Icons.scale,
                    color: Colors.blue,
                    title: '✓ MMA > 3.500 KG O SERVICIO PÚBLICO',
                    description:
                        'Vehículos con MMA (Masa Máxima Autorizada) superior a 3.500 kg son elegibles.',
                    children: [
                      const SizedBox(height: 8),
                      _buildBulletPoint(
                        'Vehículos ≤ 3.500 kg SOLO son elegibles si son:',
                      ),
                      _buildSubBulletPoint('Taxi'),
                      _buildSubBulletPoint('VTC (vehículo de transporte con conductor)'),
                      _buildSubBulletPoint('Ambulancia'),
                      _buildSubBulletPoint('Autobús escolar'),
                      _buildSubBulletPoint('Vehículo con régimen especial de servicio público'),
                    ],
                  ),
                  
                  const SizedBox(height: 16),
                  
                  _buildRuleSection(
                    icon: Icons.calendar_today,
                    color: Colors.orange,
                    title: '✓ ITV RECIENTE (últimos 13 meses)',
                    description:
                        'La fecha de inspección debe estar dentro de los últimos 13 meses desde hoy.',
                    children: [
                      const SizedBox(height: 8),
                      _buildBulletPoint(
                        'Ejemplo: En diciembre 2025 → válidas ITVs desde noviembre 2024 en adelante',
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 16),
                  
                  _buildRuleSection(
                    icon: Icons.block,
                    color: Colors.red,
                    title: '✓ SIN DUPLICADOS EN EL AÑO',
                    description:
                        'No se puede generar más de un CAE por vehículo en el mismo año natural.',
                  ),
                  
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 16),
                  
                  // Value estimates
                  Text(
                    'VALORES CAE 2025 ESTIMADOS:',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  _buildValueRow('MMA 3.501 - 7.500 kg', '~€180', Colors.blue),
                  _buildValueRow('MMA 7.501 - 12.000 kg', '~€220', Colors.blue),
                  _buildValueRow('MMA > 12.000 kg', '~€280', Colors.blue),
                  _buildValueRow('Taxis/VTC/Servicio público', '~€220', Colors.blue),
                  
                  const SizedBox(height: 16),
                  
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.account_balance_wallet,
                          color: Colors.green.shade700,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PAGO AL TRANSPORTISTA:',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '90% del valor del CAE (10% comisión de gestión)',
                                style: TextStyle(
                                  color: Colors.green.shade800,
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
          ],
        ),
      ),
    );
  }

  Widget _buildRuleSection({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
    List<Widget>? children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (children != null) ...children,
      ],
    );
  }

  Widget _buildBulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 36, top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontSize: 16)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubBulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 56, top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('- ', style: TextStyle(fontSize: 14)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValueRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
