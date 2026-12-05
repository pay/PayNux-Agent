import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app.dart';
import '../services/dashboard_controller.dart';
import '../services/native_bridge.dart';
import 'paynux_brand.dart';

const Color _muted = Color(0xFFB8C0CC);

/// Ares is a separate open-source Hermes chat app (MIT). PayNux Agent runs
/// Hermes and its dashboard on this phone; Ares connects to that dashboard.
class AresCard extends StatefulWidget {
  const AresCard({super.key});

  static const String package = 'com.hermesagent.hermes_android';
  static const String releasesUrl =
      'https://github.com/rusty4444/ares/releases/latest';
  static const String fdroidUrl =
      'https://f-droid.org/packages/com.hermesagent.hermes_android/';
  static const String playUrl =
      'https://play.google.com/store/apps/details?id=com.hermesagent.hermes_android';

  @override
  State<AresCard> createState() => _AresCardState();
}

class _AresCardState extends State<AresCard> with WidgetsBindingObserver {
  bool? _installed;
  bool? _showHelp; // null = automatic

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the store or from Ares: re-check.
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    bool installed;
    try {
      installed = await NativeBridge.isAppInstalled(AresCard.package);
    } catch (_) {
      installed = false;
    }
    if (mounted) setState(() => _installed = installed);
  }

  Future<void> _open() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    var ok = false;
    try {
      ok = await NativeBridge.launchApp(AresCard.package);
    } catch (_) {}
    if (!ok) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Could not open Ares. Is it installed?')),
      );
      _check();
    }
  }

  Future<void> _url(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  Future<void> _copy(String label, String value) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: value));
    messenger?.showSnackBar(
      SnackBar(
        content: Text('$label copied'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dash = context.watch<DashboardController>();
    final installed = _installed == true;
    final dashOn = dash.isOn;
    // Help is open by default until Ares is installed and the dashboard is on.
    final showHelp = _showHelp ?? (!installed || !dashOn);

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
                  Icons.forum_rounded,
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
                      'Ares',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _installed == null
                          ? 'Checking...'
                          : installed
                              ? 'Hermes chat app • installed'
                              : 'Hermes chat app • not installed',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _chip(installed),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: installed
                    ? FilledButton.icon(
                        onPressed: _open,
                        icon: const Icon(Icons.open_in_new, size: 18),
                        label: const Text('Open Ares'),
                      )
                    : FilledButton.icon(
                        onPressed: () => _url(AresCard.releasesUrl),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text('Get Ares'),
                      ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: showHelp ? 'Hide connection help' : 'Connection help',
                icon: Icon(
                  showHelp ? Icons.expand_less : Icons.help_outline,
                  size: 20,
                ),
                color: showHelp ? AppColors.brandAmber : Colors.white70,
                onPressed: () => setState(() => _showHelp = !showHelp),
              ),
            ],
          ),
          if (showHelp) ...[
            const SizedBox(height: 12),
            _step(
              1,
              dashOn
                  ? 'Dashboard is ON on this phone.'
                  : 'Turn the Hermes Dashboard on first.',
              trailing: dashOn
                  ? const Icon(Icons.check_circle,
                      size: 20, color: AppColors.statusGreen)
                  : TextButton(
                      onPressed: dash.busy || dash.isStarting ? null : dash.start,
                      child: Text(dash.isStarting ? 'Starting...' : 'Start'),
                    ),
            ),
            _step(2, 'In Ares: Settings, switch on NextGen, then Connect.'),
            _step(
              3,
              dash.lan
                  ? 'Use this address, then sign in with your dashboard password:'
                  : 'Use this address (no login needed on this phone):',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(30, 4, 0, 4),
              child: Row(
                children: [
                  _copyPill('Host', '127.0.0.1'),
                  const SizedBox(width: 8),
                  _copyPill('Port', '${DashboardController.port}'),
                ],
              ),
            ),
            if (dash.lan)
              const Padding(
                padding: EdgeInsets.only(left: 30, top: 6),
                child: Text(
                  'LAN mode is on, so Ares may find a Wi-Fi address like '
                  '192.168.x.x. Save 127.0.0.1 instead: it keeps working on '
                  'any network.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.statusAmber),
                ),
              ),
            if (!installed)
              Padding(
                padding: const EdgeInsets.only(left: 24, top: 8),
                child: Wrap(
                  spacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => _url(AresCard.fdroidUrl),
                      child: const Text('F-Droid'),
                    ),
                    TextButton(
                      onPressed: () => _url(AresCard.playUrl),
                      child: const Text('Google Play'),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _chip(bool installed) {
    String label;
    Color color;
    if (_installed == null) {
      label = 'CHECKING';
      color = AppColors.statusGrey;
    } else if (installed) {
      label = 'INSTALLED';
      color = AppColors.statusGreen;
    } else {
      label = 'NOT INSTALLED';
      color = AppColors.statusAmber;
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

  Widget _step(int n, String text, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.brandOrange),
            ),
            child: Text(
              '$n',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.brandOrange,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12.5, color: Colors.white),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _copyPill(String label, String value) {
    return InkWell(
      onTap: () => _copy(label, value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.terminalBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.brandOrange.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label ',
              style: const TextStyle(fontSize: 11.5, color: _muted),
            ),
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'DejaVuSansMono',
                fontSize: 12.5,
                color: AppColors.brandOrange,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.copy_rounded, size: 14, color: Colors.white54),
          ],
        ),
      ),
    );
  }
}
