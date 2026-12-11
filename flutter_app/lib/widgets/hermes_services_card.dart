import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app.dart';
import '../constants.dart';
import '../models/gateway_state.dart';
import '../models/setup_log.dart';
import '../providers/gateway_provider.dart';
import '../services/dashboard_controller.dart';
import '../services/preferences_service.dart';
import 'paynux_brand.dart';
import 'setup_terminal_panel.dart' show SetupLogView;

const Color _muted = Color(0xFFB8C0CC);
const Color _divider = Color(0x1FFFFFFF);

final RegExp _gatewayLogLine = RegExp(r'^(\S+Z)\s+\[(\w+)\]\s?(.*)$');
final RegExp _controlChars = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]');

/// Turns raw gateway log strings ("<iso time> [LEVEL] text") into terminal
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

/// One compact card for the two Hermes processes: the gateway and the web
/// dashboard. Each is a single line (status, start/stop, extras); the log,
/// auto-start and options open under the line when needed.
class HermesServicesCard extends StatefulWidget {
  const HermesServicesCard({super.key});

  @override
  State<HermesServicesCard> createState() => _HermesServicesCardState();
}

class _HermesServicesCardState extends State<HermesServicesCard> {
  final PreferencesService _prefs = PreferencesService();
  bool _gatewayAuto = false;
  bool _gatewayDetails = false;
  bool _dashboardDetails = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      await _prefs.init();
      if (mounted) setState(() => _gatewayAuto = _prefs.autoStartGateway);
    } catch (_) {}
  }

  void _setGatewayAuto(bool value) {
    setState(() => _gatewayAuto = value);
    try {
      _prefs.autoStartGateway = value;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final gw = context.watch<GatewayProvider>();
    final dash = context.watch<DashboardController>();
    final gwState = gw.state;
    final gwRunning = gwState.isRunning;
    final gwStarting = gwState.status == GatewayStatus.starting;
    final gwFailed = gwState.status == GatewayStatus.error;
    final gwDetails = _gatewayDetails || gwStarting || gwFailed;

    final dbOn = dash.isOn;
    final dbStarting = dash.isStarting;
    final dbFailed = dash.status == DashboardStatus.error;
    final dbDetails = _dashboardDetails || dbStarting || dbFailed;

    return PayNuxGlassCard(
      glow: gwRunning || dbOn,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- Gateway ----------------------------------------------------
          _serviceRow(
            icon: Icons.hub_rounded,
            title: 'Gateway',
            subtitle: _gatewaySubtitle(gwState),
            dot: _gatewayDot(gwState.status),
            primary: (gwRunning || gwStarting)
                ? _roundButton(
                    icon: Icons.stop_rounded,
                    tooltip: 'Stop gateway',
                    color: AppColors.statusRed,
                    onPressed: gw.stop,
                  )
                : _roundButton(
                    icon: Icons.play_arrow_rounded,
                    tooltip: 'Start gateway',
                    filled: true,
                    onPressed: gw.start,
                  ),
            extras: [
              _roundButton(
                icon: Icons.restart_alt,
                tooltip: 'Restart gateway',
                onPressed: gwRunning ? gw.restart : null,
              ),
            ],
            detailsOpen: gwDetails,
            onDetails: () => setState(() => _gatewayDetails = !_gatewayDetails),
          ),
          if (gwState.errorMessage != null && !gwRunning)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 4),
              child: Text(
                gwState.errorMessage!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.statusAmber,
                ),
              ),
            ),
          if (gwDetails) ...[
            const SizedBox(height: 4),
            _switchRow(
              'Auto-start with the app',
              _gatewayAuto,
              _setGatewayAuto,
            ),
            const SizedBox(height: 6),
            _terminalBox(
              title: 'PAYNUX TERMINAL • GATEWAY',
              logs: gatewayLogLines(gwState.logs),
              running: gwStarting,
              empty: 'Gateway is off. Press play to start it.',
              onCopy: gwState.logs.isEmpty
                  ? null
                  : () => _copy('Log', gwState.logs.join('\n')),
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, thickness: 1, color: _divider),
          ),

          // ---- Dashboard ---------------------------------------------------
          _serviceRow(
            icon: Icons.dashboard_customize_rounded,
            title: 'Dashboard',
            subtitle: _dashboardSubtitle(dash),
            mono: dbOn,
            subtitleColor: dbOn ? AppColors.brandOrange : _muted,
            dot: _dashboardDot(dash.status),
            primary: (dbOn || dbStarting)
                ? _roundButton(
                    icon: Icons.stop_rounded,
                    tooltip: 'Stop dashboard',
                    color: AppColors.statusRed,
                    onPressed: dash.busy ? null : dash.stop,
                  )
                : _roundButton(
                    icon: Icons.play_arrow_rounded,
                    tooltip: 'Start dashboard',
                    filled: true,
                    onPressed: dash.busy ? null : dash.start,
                  ),
            extras: [
              _roundButton(
                icon: Icons.open_in_new,
                tooltip: 'Open in browser',
                onPressed: dbOn
                    ? () => launchUrl(
                          Uri.parse(dash.url),
                          mode: LaunchMode.externalApplication,
                        )
                    : null,
              ),
            ],
            detailsOpen: dbDetails,
            onDetails: () =>
                setState(() => _dashboardDetails = !_dashboardDetails),
          ),
          if (dash.error != null && !dbOn)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 4),
              child: Text(
                dash.error!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.statusAmber,
                ),
              ),
            ),
          if (dbDetails) ...[
            const SizedBox(height: 4),
            _switchRow(
              'Auto-start with the app',
              dash.autoStart,
              dash.setAutoStart,
            ),
            _switchRow(
              'Allow other devices (0.0.0.0)',
              dash.lan,
              dash.setLan,
              subtitle: dash.lan
                  ? 'Needs a dashboard login. Applies on next start.'
                  : 'Off: only this phone can open it (127.0.0.1).',
            ),
            const SizedBox(height: 6),
            _terminalBox(
              title: 'PAYNUX TERMINAL • DASHBOARD',
              logs: dash.logs,
              running: dbStarting,
              empty: 'Dashboard is off. Press play to start it.',
              onCopy: dash.logCount == 0
                  ? null
                  : () => _copy('Log', dash.logText),
              onClear: dash.logCount == 0 ? null : dash.clearLog,
            ),
          ],
        ],
      ),
    );
  }

  // -- text and colors -------------------------------------------------------

  String _gatewaySubtitle(GatewayState s) {
    switch (s.status) {
      case GatewayStatus.running:
        return _gatewayAuto ? 'Running • auto-start' : 'Running';
      case GatewayStatus.starting:
        return 'Starting... this can take a minute';
      case GatewayStatus.error:
        return 'Not running';
      case GatewayStatus.stopped:
        return 'Stopped';
    }
  }

  String _dashboardSubtitle(DashboardController c) {
    switch (c.status) {
      case DashboardStatus.running:
        return c.url;
      case DashboardStatus.starting:
        return 'Starting... first launch can take a minute';
      case DashboardStatus.error:
        return 'Not running';
      case DashboardStatus.stopped:
        return 'Off';
    }
  }

  Color _gatewayDot(GatewayStatus s) {
    switch (s) {
      case GatewayStatus.running:
        return AppColors.statusGreen;
      case GatewayStatus.starting:
        return AppColors.statusAmber;
      case GatewayStatus.error:
        return AppColors.statusRed;
      case GatewayStatus.stopped:
        return AppColors.statusGrey;
    }
  }

  Color _dashboardDot(DashboardStatus s) {
    switch (s) {
      case DashboardStatus.running:
        return AppColors.statusGreen;
      case DashboardStatus.starting:
        return AppColors.statusAmber;
      case DashboardStatus.error:
        return AppColors.statusRed;
      case DashboardStatus.stopped:
        return AppColors.statusGrey;
    }
  }

  // -- pieces ----------------------------------------------------------------

  Widget _serviceRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color dot,
    required Widget primary,
    required List<Widget> extras,
    required bool detailsOpen,
    required VoidCallback onDetails,
    bool mono = false,
    Color subtitleColor = _muted,
  }) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFF2B1F1B),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 20, color: AppColors.brandOrange),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: mono ? 11 : 12,
                  fontFamily: mono ? 'DejaVuSansMono' : null,
                  color: subtitleColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        primary,
        for (final e in extras) ...[const SizedBox(width: 6), e],
        const SizedBox(width: 6),
        _roundButton(
          icon: detailsOpen ? Icons.expand_less : Icons.terminal,
          tooltip: detailsOpen ? 'Hide log and options' : 'Log and options',
          color: detailsOpen ? AppColors.brandAmber : null,
          onPressed: onDetails,
        ),
      ],
    );
  }

  /// Round 38 dp icon button; [filled] is the primary "start" action.
  Widget _roundButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    bool filled = false,
    Color? color,
  }) {
    final tint = color ?? Colors.white70;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? AppColors.accent : Colors.transparent,
        shape: CircleBorder(
          side: filled
              ? BorderSide.none
              : BorderSide(color: tint.withValues(alpha: 0.45)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 20,
              color: onPressed == null
                  ? Colors.white24
                  : (filled ? Colors.white : tint),
            ),
          ),
        ),
      ),
    );
  }

  Widget _switchRow(
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    String? subtitle,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                ],
              ),
            ),
            Switch(
              value: value,
              activeTrackColor: AppColors.brandOrange,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copy(String label, String text) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger?.showSnackBar(
      SnackBar(
        content: Text('$label copied'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _terminalBox({
    required String title,
    required List<SetupLogLine> logs,
    required bool running,
    required String empty,
    required VoidCallback? onCopy,
    VoidCallback? onClear,
  }) {
    return Container(
      height: 210,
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
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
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
                  onPressed: onCopy,
                ),
                if (onClear != null)
                  IconButton(
                    tooltip: 'Clear log',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                    color: Colors.white70,
                    onPressed: onClear,
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: SetupLogView(
                logs: logs,
                running: running,
                emptyText: empty,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
