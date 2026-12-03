import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app.dart';
import '../screens/configure_screen.dart';
import '../screens/onboarding_screen.dart';
import '../services/hermes_setup_controller.dart';
import 'paynux_brand.dart';
import 'setup_terminal_panel.dart' show SetupLogView;

const Color _muted = Color(0xFFB8C0CC);

/// One card for Hermes onboarding and configuration: shows whether Hermes is
/// configured, opens the interactive setup wizard, and can run `hermes status`
/// into a mini terminal.
class HermesSetupCard extends StatefulWidget {
  const HermesSetupCard({super.key});

  @override
  State<HermesSetupCard> createState() => _HermesSetupCardState();
}

class _HermesSetupCardState extends State<HermesSetupCard> {
  final HermesSetupController _c = HermesSetupController();
  bool _details = false;

  @override
  void initState() {
    super.initState();
    _c.refresh();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _openWizard(bool configured) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            configured ? const ConfigureScreen() : const OnboardingScreen(),
      ),
    );
    // The wizard may have changed the configuration.
    if (mounted) _c.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final configured = _c.configFound == true;
        final showTerminal = _details || _c.hasTerminal;

        return PayNuxGlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2B1F1B),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.rocket_launch_rounded,
                      size: 21,
                      color: AppColors.brandOrange,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Hermes Setup',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _subtitle(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _chip(configured),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: configured
                        ? OutlinedButton.icon(
                            onPressed: () => _openWizard(true),
                            icon: const Icon(Icons.tune_rounded, size: 18),
                            label: const Text('Reconfigure'),
                          )
                        : FilledButton.icon(
                            onPressed: () => _openWizard(false),
                            icon: const Icon(
                              Icons.rocket_launch_rounded,
                              size: 18,
                            ),
                            label: const Text('Start setup'),
                          ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Run hermes status',
                    icon: _c.running
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.brandOrange,
                            ),
                          )
                        : const Icon(Icons.fact_check_outlined, size: 20),
                    color: Colors.white70,
                    onPressed: _c.running
                        ? null
                        : () {
                            setState(() => _details = true);
                            _c.runStatus();
                          },
                  ),
                  IconButton(
                    tooltip: showTerminal ? 'Hide output' : 'Show output',
                    icon: Icon(
                      showTerminal ? Icons.expand_less : Icons.terminal,
                      size: 20,
                    ),
                    color: showTerminal ? AppColors.brandAmber : Colors.white70,
                    onPressed: () => setState(() => _details = !_details),
                  ),
                ],
              ),
              if (showTerminal) ...[
                const SizedBox(height: 10),
                _terminal(),
              ],
            ],
          ),
        );
      },
    );
  }

  String _subtitle() {
    if (_c.checking && _c.configFound == null) return 'Checking...';
    if (_c.configFound == true) {
      final n = _c.savedValues;
      return n > 0 ? 'Configured • $n saved keys' : 'Configured';
    }
    if (_c.configFound == false) return 'Not configured yet: provider and API key';
    return 'Provider, API keys and gateway settings';
  }

  Widget _chip(bool configured) {
    String label;
    Color color;
    if (_c.checking && _c.configFound == null) {
      label = 'CHECKING';
      color = AppColors.statusGrey;
    } else if (configured) {
      label = 'CONFIGURED';
      color = AppColors.statusGreen;
    } else if (_c.configFound == false) {
      label = 'SETUP NEEDED';
      color = AppColors.statusAmber;
    } else {
      label = 'UNKNOWN';
      color = AppColors.statusGrey;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _terminal() {
    final running = _c.running;
    return Container(
      height: 220,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.terminalBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.brandOrange.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 2, 2, 2),
            color: AppColors.panelBg,
            child: Row(
              children: [
                const Icon(Icons.terminal, size: 16, color: AppColors.brandAmber),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'PAYNUX TERMINAL • HERMES STATUS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'DejaVuSansMono',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandAmber,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy output',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  color: Colors.white70,
                  onPressed: _c.logCount == 0
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          await Clipboard.setData(
                            ClipboardData(text: _c.logText),
                          );
                          messenger?.showSnackBar(
                            const SnackBar(
                              content: Text('Output copied'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                ),
                if (running)
                  IconButton(
                    tooltip: 'Cancel',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.stop_circle_outlined, size: 20),
                    color: AppColors.statusRed,
                    onPressed: _c.cancel,
                  )
                else
                  IconButton(
                    tooltip: 'Clear',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                    color: Colors.white70,
                    onPressed: _c.logCount == 0 ? null : _c.dismiss,
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: SetupLogView(
                logs: _c.logs,
                running: running,
                emptyText: r'Press the check icon to run "hermes status".',
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
