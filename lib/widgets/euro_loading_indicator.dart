import 'package:flutter/material.dart';

/// Custom loading indicator with rotating Euro (€) sign
/// Matches the CAE Monetizer branding
class EuroLoadingIndicator extends StatefulWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const EuroLoadingIndicator({
    Key? key,
    this.size = 40.0,
    this.color = Colors.green,
    this.strokeWidth = 3.0,
  }) : super(key: key);

  @override
  State<EuroLoadingIndicator> createState() => _EuroLoadingIndicatorState();
}

class _EuroLoadingIndicatorState extends State<EuroLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 2), // Slow rotation (2 seconds per rotation)
      vsync: this,
    )..repeat(); // Infinite loop
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.rotate(
          angle: _controller.value * 2 * 3.14159, // Full 360° rotation
          child: child,
        );
      },
      child: Icon(
        Icons.euro,
        size: widget.size,
        color: widget.color,
      ),
    );
  }
}

/// Small variant for buttons
class EuroLoadingIndicatorSmall extends StatelessWidget {
  final Color color;

  const EuroLoadingIndicatorSmall({
    Key? key,
    this.color = Colors.white,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EuroLoadingIndicator(
      size: 20.0,
      color: color,
    );
  }
}

/// Large variant for main screen
class EuroLoadingIndicatorLarge extends StatelessWidget {
  final Color color;

  const EuroLoadingIndicatorLarge({
    Key? key,
    this.color = Colors.green,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return EuroLoadingIndicator(
      size: 80.0,
      color: color,
    );
  }
}
