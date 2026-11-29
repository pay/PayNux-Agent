import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/gateway_provider.dart';
import '../widgets/gateway_controls.dart';
import '../widgets/status_card.dart';
import 'configure_screen.dart';
import 'onboarding_screen.dart';
import 'terminal_screen.dart';
import 'logs_screen.dart';
import 'settings_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  static const Color _background = Color(0xFF0A0D12);
  static const Color _surface = Color(0xFF151A22);
  static const Color _elevated = Color(0xFF202630);
  static const Color _border = Color(0xFF303946);
  static const Color _orange = Color(0xFFFF5722);
  static const Color _red = Color(0xFFFF3D00);
  static const Color _muted = Color(0xFF9AA5B4);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 20,
        title: const Row(
          children: [
            Icon(Icons.bolt_rounded, color: _orange, size: 24),
            SizedBox(width: 9),
            Text(
              'PayNux',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            SizedBox(width: 5),
            Text(
              'AGENT',
              style: TextStyle(
                color: _muted,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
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
            const SizedBox(height: 24),

            _sectionLabel('GATEWAY CONTROL'),
            const SizedBox(height: 11),
            const GatewayControls(),

            const SizedBox(height: 12),
            Consumer<GatewayProvider>(
              builder: (context, provider, _) {
                return _buildStatusCard(
                  Theme.of(context),
                  'Gateway',
                  provider.statusLabel,
                  icon: provider.isRunning
                      ? Icons.check_circle_rounded
                      : Icons.power_settings_new_rounded,
                  color: provider.statusColor,
                );
              },
            ),

            const SizedBox(height: 25),
            Row(
              children: [
                _sectionLabel('QUICK ACCESS'),
                const Spacer(),
                const Text(
                  '4 TOOLS',
                  style: TextStyle(
                    color: Color(0xFF687384),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),

            _buildActionCard(
              title: 'Terminal',
              subtitle: 'Linux shell · command line',
              icon: Icons.terminal_rounded,
              featured: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TerminalScreen()),
              ),
            ),
            const SizedBox(height: 10),

            _buildActionCard(
              title: 'Onboarding',
              subtitle: 'API keys & initial setup',
              icon: Icons.rocket_launch_rounded,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const OnboardingScreen()),
              ),
            ),
            const SizedBox(height: 10),

            _buildActionCard(
              title: 'Configure',
              subtitle: 'Gateway configuration',
              icon: Icons.tune_rounded,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ConfigureScreen()),
              ),
            ),
            const SizedBox(height: 10),

            _buildActionCard(
              title: 'Logs',
              subtitle: 'Activity & system logs',
              icon: Icons.receipt_long_rounded,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LogsScreen()),
              ),
            ),

            const SizedBox(height: 26),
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
    );
  }

  Widget _buildBrandHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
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
      child: Row(
        children: [
          Container(
            width: 61,
            height: 61,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_orange, _red],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: _orange.withAlpha(65),
                  blurRadius: 22,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
          const SizedBox(width: 15),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your workspace',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'AI-powered Linux environment',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 11,
                  ),
                ),
                SizedBox(height: 9),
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

  Widget _buildActionCard({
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: featured ? _orange.withAlpha(100) : _border,
              width: featured ? 1 : 0.7,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: featured
                      ? LinearGradient(
                          colors: [_orange.withAlpha(40), _red.withAlpha(20)],
                        )
                      : null,
                  color: featured ? null : _elevated,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  color: featured ? _orange : const Color(0xFFB5BFCC),
                  size: 22,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: featured ? _orange : const Color(0xFF697586),
                size: 15,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(
    ThemeData theme,
    String title,
    String value, {
    required IconData icon,
    required Color color,
  }) {
    return StatusCard(
      title: title,
      value: value,
      icon: icon,
      iconColor: color,
    );
  }
}
