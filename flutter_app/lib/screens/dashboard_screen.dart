import 'package:flutter/material.dart';

import '../app.dart';
import '../widgets/dashboard_card.dart';
import '../widgets/paynux_brand.dart';
import '../widgets/gateway_controls.dart';
import 'configure_screen.dart';
import 'onboarding_screen.dart';
import 'terminal_screen.dart';
import 'logs_screen.dart';
import 'settings_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  static const Color _surface = AppColors.panelBg;
  static const Color _elevated = Color(0xFF1B212B);
  static const Color _border = Color(0x4DFF7A00);
  static const Color _orange = AppColors.brandOrange;
  static const Color _red = AppColors.brandRed;
  static const Color _muted = Color(0xFFB8C0CC);

  @override
  Widget build(BuildContext context) {
    return PayNuxBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 20,
        title: const PayNuxWordmark(compact: true),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined, size: 21),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
          const SizedBox(width: 5),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildBrandHeader(),
            const SizedBox(height: 20),

            _sectionLabel('GATEWAY CONTROL'),
            const SizedBox(height: 10),
            const GatewayControls(),

            const SizedBox(height: 22),
            _sectionLabel('DASHBOARD'),
            const SizedBox(height: 10),
            const DashboardCard(),

            const SizedBox(height: 22),
            _sectionLabel('QUICK ACCESS'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildTile(
                    title: 'Terminal',
                    subtitle: 'Linux shell',
                    icon: Icons.terminal_rounded,
                    featured: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TerminalScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTile(
                    title: 'Onboarding',
                    subtitle: 'API keys & setup',
                    icon: Icons.rocket_launch_rounded,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const OnboardingScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildTile(
                    title: 'Configure',
                    subtitle: 'Gateway config',
                    icon: Icons.tune_rounded,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ConfigureScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTile(
                    title: 'Logs',
                    subtitle: 'Activity & logs',
                    icon: Icons.receipt_long_rounded,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LogsScreen()),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),
            Center(
              child: Column(
                children: [
                  Container(
                    width: 32,
                    height: 3,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_orange, _red],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'PAYNUX AGENT',
                    style: TextStyle(
                      color: Color(0xFF586272),
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ));
  }

  /// Header card with the PayNux robot mascot emerging from its bottom edge.
  Widget _buildBrandHeader() {
    return Container(
      width: double.infinity,
      height: 132,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF251712),
            Color(0xFF171820),
            Color(0xFF151A22),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _orange.withAlpha(65)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -4,
            bottom: 0,
            height: 132,
            child: Image.asset(
              'assets/paynux_mascot.png',
              fit: BoxFit.fitHeight,
              semanticLabel: 'PayNux robot mascot',
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 0, 150, 0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your workspace',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Smart Agent • Always Online',
                  maxLines: 2,
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
                SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.circle, color: _orange, size: 7),
                    SizedBox(width: 6),
                    Text(
                      'CONTROL CENTER',
                      style: TextStyle(
                        color: _orange,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: Text(
        text,
        style: const TextStyle(
          color: _muted,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  /// Compact quick-access tile (2 per row).
  Widget _buildTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    bool featured = false,
  }) {
    return Material(
      color: featured ? const Color(0xFF211711) : _surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: featured ? _orange.withAlpha(100) : _border,
              width: featured ? 1 : 0.7,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: featured
                      ? LinearGradient(
                          colors: [_orange.withAlpha(40), _red.withAlpha(20)],
                        )
                      : null,
                  color: featured ? null : _elevated,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  color: featured ? _orange : const Color(0xFFB5BFCC),
                  size: 20,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
