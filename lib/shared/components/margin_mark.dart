import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/colors.dart';

enum MarginState {
  idle,
  listening,
  thinking,
  processing,
  ideaFound,
  celebrating,
  resting,
  error,
}

/// Editorial brand & state mark for MARGIN.
///
/// Replaces character mascots with a calm, geometric Midnight Bloom spark
/// and progress/listening ring that respects `prefers-reduced-motion`.
class MarginMark extends StatefulWidget {
  final MarginState state;
  final double size;
  final bool isListening;
  final bool isProcessing;
  final double? progress;
  final VoidCallback? onTap;

  const MarginMark({
    super.key,
    this.state = MarginState.idle,
    this.size = 56,
    this.isListening = false,
    this.isProcessing = false,
    this.progress,
    this.onTap,
  });

  @override
  State<MarginMark> createState() => _MarginMarkState();
}

class _MarginMarkState extends State<MarginMark>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  MarginState get _effectiveState {
    if (widget.isListening) return MarginState.listening;
    if (widget.isProcessing) return MarginState.processing;
    return widget.state;
  }

  Color _accentForState(MarginState state) {
    switch (state) {
      case MarginState.listening:
        return MarginColors.lavender;
      case MarginState.thinking:
      case MarginState.processing:
        return MarginColors.sky;
      case MarginState.ideaFound:
        return MarginColors.butter;
      case MarginState.celebrating:
        return MarginColors.mint;
      case MarginState.resting:
        return MarginColors.textMuted;
      case MarginState.error:
        return MarginColors.peach;
      case MarginState.idle:
        return MarginColors.lavender;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeState = _effectiveState;
    final accent = _accentForState(activeState);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final animate = !reduceMotion &&
        (activeState == MarginState.listening ||
            activeState == MarginState.thinking ||
            activeState == MarginState.processing);

    Widget mark = Semantics(
      label: 'MARGIN status: ${activeState.name}',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final pulse = animate
              ? 0.5 + 0.5 * math.sin(_controller.value * 2 * math.pi)
              : 0.0;
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _MarginMarkPainter(
                state: activeState,
                accent: accent,
                pulse: pulse,
                progress: widget.progress,
              ),
            ),
          );
        },
      ),
    );

    if (widget.onTap != null) {
      mark = GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: mark,
      );
    }

    return mark;
  }
}

class _MarginMarkPainter extends CustomPainter {
  final MarginState state;
  final Color accent;
  final double pulse;
  final double? progress;

  _MarginMarkPainter({
    required this.state,
    required this.accent,
    required this.pulse,
    this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.42;

    // Subtle halo
    final haloPaint = Paint()
      ..color = accent.withValues(alpha: 0.08 + pulse * 0.08)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * (1.0 + pulse * 0.08), haloPaint);

    // Outer hairline ring
    final ringPaint = Paint()
      ..color = accent.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, size.width * 0.025);
    canvas.drawCircle(center, radius, ringPaint);

    // Progress arc when processing
    if (progress != null && progress! > 0) {
      final arcPaint = Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(2.0, size.width * 0.04);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress!.clamp(0.0, 1.0),
        false,
        arcPaint,
      );
    }

    // Center 4-point editorial spark
    final sparkR = radius * 0.48;
    final innerR = sparkR * 0.26;
    final path = Path()
      ..moveTo(center.dx, center.dy - sparkR)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + sparkR, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + sparkR)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - sparkR, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - sparkR)
      ..close();

    final sparkPaint = Paint()
      ..color = accent.withValues(alpha: state == MarginState.resting ? 0.55 : 0.95)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, sparkPaint);

    // Subtle inner core dot
    canvas.drawCircle(
      center,
      innerR * 0.55,
      Paint()..color = MarginColors.background,
    );
  }

  @override
  bool shouldRepaint(covariant _MarginMarkPainter oldDelegate) {
    return oldDelegate.state != state ||
        oldDelegate.accent != accent ||
        oldDelegate.pulse != pulse ||
        oldDelegate.progress != progress;
  }
}
