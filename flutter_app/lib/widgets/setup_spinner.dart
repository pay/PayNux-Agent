import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../app.dart';
import '../models/setup_log.dart';

/// Ring spinner that keeps rotating for as long as the setup runs, then turns
/// into a result icon (success / error / cancelled).
class SetupSpinner extends StatefulWidget {
  final SetupRunStatus status;
  final double size;

  const SetupSpinner({super.key, required this.status, this.size = 56});

  @override
  State<SetupSpinner> createState() => _SetupSpinnerState();
}

class _SetupSpinnerState extends State<SetupSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant SetupSpinner old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.status == SetupRunStatus.running) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    switch (widget.status) {
      case SetupRunStatus.running:
        return SizedBox(
          width: s,
          height: s,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(painter: _RingPainter(_c.value)),
          ),
        );
      case SetupRunStatus.completed:
        return _badge(Icons.check_rounded, AppColors.statusGreen, s);
      case SetupRunStatus.failed:
        return _badge(Icons.close_rounded, AppColors.statusRed, s);
      case SetupRunStatus.cancelled:
        return _badge(Icons.stop_rounded, AppColors.statusGrey, s);
      case SetupRunStatus.idle:
        return _badge(Icons.play_arrow_rounded, AppColors.brandOrange, s);
    }
  }

  Widget _badge(IconData icon, Color color, double s) {
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 3),
        color: color.withValues(alpha: 0.12),
      ),
      child: Icon(icon, color: color, size: s * 0.55),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double t;
  _RingPainter(this.t);

  static const int _segments = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 4;
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * 2 * math.pi);
    canvas.translate(-center.dx, -center.dy);

    const step = 2 * math.pi / _segments;
    for (var i = 0; i < _segments; i++) {
      final f = i / (_segments - 1);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5
        ..color = Color.lerp(AppColors.brandRed, AppColors.brandAmber, f)!
            .withValues(alpha: 0.2 + 0.8 * f);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * step,
        step * 0.6,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.t != t;
}
