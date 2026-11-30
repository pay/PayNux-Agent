import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app.dart';

/// Shared PayNux look (same as the setup screen): dark background with a warm
/// glow in the top-right corner.
class PayNuxBackground extends StatelessWidget {
  final Widget child;
  const PayNuxBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.darkBg,
        gradient: RadialGradient(
          center: Alignment(1.0, -1.0),
          radius: 1.3,
          colors: [Color(0xFF3A0F0A), AppColors.darkBg],
        ),
      ),
      child: child,
    );
  }
}

/// P logo + "PayNux Agent" wordmark. [compact] is the single-line variant for
/// app bars.
class PayNuxWordmark extends StatelessWidget {
  final bool compact;
  const PayNuxWordmark({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final size = compact ? 19.0 : 28.0;
    final logo = compact ? 30.0 : 52.0;

    final name = Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Pay'),
          const TextSpan(
            text: 'Nux',
            style: TextStyle(color: AppColors.brandOrange),
          ),
          TextSpan(
            text: ' Agent',
            style: TextStyle(fontSize: compact ? 12 : 18),
          ),
        ],
      ),
      style: GoogleFonts.inter(
        fontSize: size,
        fontWeight: FontWeight.w900,
        fontStyle: FontStyle.italic,
        color: Colors.white,
        height: 1.0,
      ),
    );

    return Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Image.asset('assets/paynux_logo.png', width: logo, height: logo),
        SizedBox(width: compact ? 8 : 10),
        if (compact)
          name
        else
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                name,
                const SizedBox(height: 3),
                const Text(
                  'Smart Agent • Always Online',
                  style: TextStyle(fontSize: 12, color: Color(0xFFB8C0CC)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Dark card with an orange border; [glow] adds the red glow used while
/// something is running.
class PayNuxGlassCard extends StatelessWidget {
  final Widget child;
  final bool glow;
  final EdgeInsets padding;

  const PayNuxGlassCard({
    super.key,
    required this.child,
    this.glow = false,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.panelBg.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.brandOrange.withValues(alpha: glow ? 0.8 : 0.35),
        ),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: AppColors.brandRed.withValues(alpha: 0.25),
                  blurRadius: 18,
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}
