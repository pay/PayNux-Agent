import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app.dart';
import '../constants.dart';
import '../models/gateway_state.dart';
import '../models/setup_log.dart';
import '../providers/gateway_provider.dart';
import '../screens/logs_screen.dart';
import '../services/preferences_service.dart';
import 'paynux_brand.dart';
import 'setup_terminal_panel.dart' show SetupLogView;

const Color _muted = Color(0xFFB8C0CC);

final RegExp _gatewayLogLine = RegExp(r'^(\S+Z)\s+\[(\w+)\]\s?(.*)$');
final RegExp _controlChars = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]');

/// Turns raw gateway log strings ("ISO timestamp [LEVEL] text") into terminal
/// lines. Only the newest [limit] lines are kept so the card stays light.
List<SetupLogLine> gatewayLogLines(List<String> raw, {int limit = 200}) {
  final start = raw.length > limit ? raw.length - limit : 0;
  final out = <SetupLogLine>[];
  for (var i = start; i < raw.length; i++) {
    final clean = raw[i]
        .replaceAll(AppConstants.ansiEscape, '')
        .replaceAll(_controlChars, '')
        .trimRight();
    if (clean.isEmpty) continue;
    var time = DateTime.now();
    var kind = SetupLogKind.stdout;
    var text = clean;
    final m = _gatewayLogLine.firstMatch(clean);
    if (m != null) {
      time = DateTime.tryParse(m.group(1)!)?.toLocal() ?? time;
      text = m.group(3) ?? '';
      switch (m.group(2)) {
        case 'ERR':
        case 'ERROR':
        case 'WARN':
          kind = SetupLogKind.stderr;
        case 'DIAG':
          kind = SetupLogKind.info;
        default:
          kind = SetupLogKind.stdout;
      }
    }
    if (text.trim().isEmpty) continue;
    out.add(SetupLogLine(time, kind, text));
  }
  return out;
}

/// Gateway card: on/off state, Start/Stop/Restart, auto-start and a mini
/// terminal with the live gateway log (same look as the Dashboard card).
class GatewayControls extends StatefulWidget {
  const GatewayControls({super.key});

  @override
  State<GatewayControls> createState() => _GatewayControlsState();
}

class _GatewayControlsState extends State<GatewayControls> {
  final PreferencesService _prefs = PreferencesService();
  bool _autoStart = false;
  bool _details = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      await _prefs.init();
      if (mounted) setState(() => _autoStart = _prefs.autoStartGateway);
    } catch (_) {}
  }

  void _setAutoStart(bool value) {
    setState(() => _autoStart = value);
    try {
      _prefs.autoStartGateway = value;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GatewayProvider>(
      builder: (context, provider, _) {
        final state = provider.state;
        final running = state.isRunning;
        final starting = state.status == GatewayStatus.starting;
        final failed = state.status == GatewayStatus.error;
        final showDetails = _details || starting || failed;

        return PayNuxGlassCard(
          glow: running,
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
                      Icons.hub_rounded,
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
                          'Gateway',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _subtitle(state),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _chip(state.status),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: (running || starting)
                        ? OutlinedButton.icon(
                            onPressed: provider.stop,
                            icon: const Icon(Icons.stop_rounded, size: 18),
                            label: const Text('Stop'),
                          )
                        : FilledButton.icon(
                            onPressed: provider.start,
                            icon: const Icon(Icons.play_arrow_rounded, size: 20),
                            label: const Text('Start gateway'),
                          ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Restart gateway',
                    icon: const Icon(Icons.restart_alt, size: 22),
                    color: Colors.white70,
                    onPressed: running ? provider.restart : null,
                  ),
                  IconButton(
                    tooltip: 'Full logs',
                    icon: const Icon(Icons.article_outlined, size: 20),
                    color: Colors.white70,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LogsScreen()),
                    ),
                  ),
                  IconButton(
                    tooltip: showDetails ? 'Hide log' : 'Live log',
                    icon: Icon(
                      showDetails ? Icons.expand_less : Icons.terminal,
                      size: 20,
                    ),
                    color: showDetails ? AppColors.brandAmber : Colors.white70,
                    onPressed: () => setState(() => _details = !_details),
                  ),
                ],
              ),
              if (state.errorMessage != null && !running)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    state.errorMessage!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.statusAmber,
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              InkWell(
                onTap: () => _setAutoStart(!_autoStart),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Auto-start with the app',
                          style: TextStyle(fontSize: 13, color: Colors.white),
                        ),
                      ),
                      Switch(
                        value: _autoStart,
                        activeTrackColor: AppColors.brandOrange,
                        onChanged: _setAutoStart,
                      ),
                    ],
                  ),
                ),
              ),
              if (showDetails) ...[
                const SizedBox(height: 8),
                _terminal(context, state, starting),
              ],
            ],
          ),
        );
      },
    );
  }

  String _subtitle(GatewayState state) {
    switch (state.status) {
      case GatewayStatus.running:
        return 'Hermes gateway is running';
      case GatewayStatus.starting:
        return 'Starting... this can take a minute';
      case GatewayStatus.error:
        return 'Not running';
      case GatewayStatus.stopped:
        return 'Stopped';
    }
  }

  Widget _chip(GatewayStatus status) {
    String label;
    Color color;
    switch (status) {
      case GatewayStatus.running:
        label = 'RUNNING';
        color = AppColors.statusGreen;
      case GatewayStatus.starting:
        label = 'STARTING';
        color = AppColors.statusAmber;
      case GatewayStatus.error:
        label = 'ERROR';
        color = AppColors.statusRed;
      case GatewayStatus.stopped:
        label = 'STOPPED';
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
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _terminal(BuildContext context, GatewayState state, bool running) {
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
                    'PAYNUX TERMINAL • GATEWAY',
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
                  tooltip: 'Copy log',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  color: Colors.white70,
                  onPressed: state.logs.isEmpty
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          await Clipboard.setData(
                            ClipboardData(text: state.logs.join('\n')),
                          );
                          messenger?.showSnackBar(
                            const SnackBar(
                              content: Text('Log copied'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: SetupLogView(
                logs: gatewayLogLines(state.logs),
                running: running,
                emptyText: 'Gateway is off. Press Start gateway.',
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
