import 'package:flutter/material.dart';
import 'dart:ui' as ui;

/// An attractive animated loading widget with SVG-style design
class LoadingWidget extends StatefulWidget {
  /// The size of the loading indicator
  final double size;
  
  /// Optional text to display below the loading indicator
  final String? message;
  
  /// Optional color for the loading indicator (defaults to primary color)
  final Color? color;
  
  /// The stroke width of the loading circles
  final double strokeWidth;

  const LoadingWidget({
    super.key,
    this.size = 60.0,
    this.message,
    this.color,
    this.strokeWidth = 4.0,
  });

  @override
  State<LoadingWidget> createState() => _LoadingWidgetState();
}

class _LoadingWidgetState extends State<LoadingWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();

    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).primaryColor;
    
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return CustomPaint(
                painter: _LoadingPainter(
                  progress: _animation.value,
                  color: color,
                  strokeWidth: widget.strokeWidth,
                ),
              );
            },
          ),
        ),
        if (widget.message != null) ...[
          const SizedBox(height: 16),
          Text(
            widget.message!,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 16,
            ),
          ),
        ],
      ],
    );
  }
}

class _LoadingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;

  _LoadingPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - strokeWidth;

    // Create gradient shader
    final gradient = ui.Gradient.sweep(
      center,
      [
        color.withOpacity(0.3),
        color.withOpacity(0.6),
        color,
        color.withOpacity(0.6),
        color.withOpacity(0.3),
      ],
      [0.0, 0.25, 0.5, 0.75, 1.0],
    );

    // Outer circle
    final outerPaint = Paint()
      ..shader = gradient
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final outerRadius = radius;
    final outerCircumference = 2 * 3.14159 * outerRadius;
    final outerDashLength = outerCircumference * 0.4;
    
    final outerDashOffset = progress * outerCircumference;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerRadius),
      outerDashOffset,
      outerDashLength,
      false,
      outerPaint,
    );

    // Middle circle (rotating in opposite direction)
    final middlePaint = Paint()
      ..shader = gradient
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.75
      ..strokeCap = StrokeCap.round;

    final middleRadius = radius * 0.75;
    final middleCircumference = 2 * 3.14159 * middleRadius;
    final middleDashLength = middleCircumference * 0.35;
    
    final middleDashOffset = (1 - progress) * middleCircumference;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: middleRadius),
      middleDashOffset,
      middleDashLength,
      false,
      middlePaint,
    );

    // Inner circle
    final innerPaint = Paint()
      ..shader = gradient
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.6
      ..strokeCap = StrokeCap.round;

    final innerRadius = radius * 0.5;
    final innerCircumference = 2 * 3.14159 * innerRadius;
    final innerDashLength = innerCircumference * 0.3;
    
    final innerDashOffset = progress * innerCircumference;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerRadius),
      innerDashOffset,
      innerDashLength,
      false,
      innerPaint,
    );

    // Center dot with pulsing effect
    final dotOpacity = 0.5 + 0.5 * (0.5 + 0.5 * (progress * 2 % 1 < 1 ? 1 - (progress * 2 % 1) : (progress * 2 % 1) - 1));
    final dotPaint = Paint()
      ..color = color.withOpacity(dotOpacity)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius * 0.15, dotPaint);
  }

  @override
  bool shouldRepaint(_LoadingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

