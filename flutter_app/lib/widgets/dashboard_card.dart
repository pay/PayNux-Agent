import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app.dart';
import '../services/dashboard_controller.dart';
import 'paynux_brand.dart';
import 'setup_terminal_panel.dart' show SetupLogView;

const Color _muted = Color(0xFFB8C0CC);

/// Home card for the Hermes web dashboard: on/off state, Start/Stop, open,
/// auto-start and a mini terminal with the dashboard output.
class DashboardCard extends StatefulWidget {
  const DashboardCard({super.key});

  @override
  State<DashboardCard> createState() => _DashboardCardState();
}

class _DashboardCardState extends State<DashboardCard> {
  bool _details = false;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DashboardController>();
    final on = c.isOn;
    final starting = c.isStarting;
    final failed = c.status == DashboardStatus.error;
    final showDetails = _details || starting || failed;

    return PayNuxGlassCard(
      glow: on,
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
                  Icons.dashboard_customize_rounded,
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
                      'Hermes Dashboard',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitle(c),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontFamily: on ? 'DejaVuSansMono' : null,
                        color: on ? AppColors.brandOrange : _muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _chip(c),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: (on || starting)
                    ? OutlinedButton.icon(
                        onPressed: c.busy ? null : c.stop,
                        icon: const Icon(Icons.stop_rounded, size: 18),
                        label: const Text('Stop'),
                      )
                    : FilledButton.icon(
                        onPressed: c.busy ? null : c.start,
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: const Text('Start dashboard'),
                      ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Open dashboard',
                icon: const Icon(Icons.open_in_new, size: 20),
                color: Colors.white70,
                onPressed: on
                    ? () => launchUrl(
                          Uri.parse(c.url),
                          mode: LaunchMode.externalApplication,
                        )
                    : null,
              ),
              IconButton(
                tooltip: 'Copy URL',
                icon: const Icon(Icons.copy_rounded, size: 20),
                color: Colors.white70,
                onPressed: () async {
                  final messenger = ScaffoldMessenger.maybeOf(context);
                  await Clipboard.setData(ClipboardData(text: c.url));
                  messenger?.showSnackBar(
                    const SnackBar(
                      content: Text('URL copied'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: showDetails ? 'Hide log' : 'Options and log',
                icon: Icon(
                  showDetails ? Icons.expand_less : Icons.terminal,
                  size: 20,
                ),
                color: showDetails ? AppColors.brandAmber : Colors.white70,
                onPressed: () => setState(() => _details = !_details),
              ),
            ],
          ),
          if (c.error != null && !on)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                c.error!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.statusAmber,
                ),
              ),
            ),
          const SizedBox(height: 4),
          _switchRow(
            'Auto-start with the app',
            c.autoStart,
            c.setAutoStart,
          ),
          if (showDetails) ...[
            _switchRow(
              'Allow other devices (0.0.0.0)',
              c.lan,
              c.setLan,
              subtitle: c.lan
                  ? 'Needs a dashboard login. Applies on next start.'
                  : 'Off: only this phone can open it (127.0.0.1).',
            ),
            const SizedBox(height: 8),
            _terminal(c, starting),
          ],
        ],
      ),
    );
  }

  String _subtitle(DashboardController c) {
    switch (c.status) {
      case DashboardStatus.running:
        return c.url;
      case DashboardStatus.starting:
        return 'Starting... the first launch can take a minute';
      case DashboardStatus.error:
        return 'Not running';
      case DashboardStatus.stopped:
        return 'Off';
    }
  }

  Widget _chip(DashboardController c) {
    String label;
    Color color;
    switch (c.status) {
      case DashboardStatus.running:
        label = 'ON';
        color = AppColors.statusGreen;
      case DashboardStatus.starting:
        label = 'STARTING';
        color = AppColors.statusAmber;
      case DashboardStatus.error:
        label = 'ERROR';
        color = AppColors.statusRed;
      case DashboardStatus.stopped:
        label = 'OFF';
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

  Widget _terminal(DashboardController c, bool running) {
    return Container(
      height: 200,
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
                    'PAYNUX TERMINAL • DASHBOARD',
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
                  onPressed: c.logCount == 0
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          await Clipboard.setData(
                            ClipboardData(text: c.logText),
                          );
                          messenger?.showSnackBar(
                            const SnackBar(
                              content: Text('Log copied'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                ),
                IconButton(
                  tooltip: 'Clear log',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                  color: Colors.white70,
                  onPressed: c.logCount == 0 ? null : c.clearLog,
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: SetupLogView(
                logs: c.logs,
                running: running,
                emptyText: 'Dashboard is off. Press Start dashboard.',
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
