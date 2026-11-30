import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app.dart';
import '../constants.dart';
import '../services/dev_tools_controller.dart';
import '../services/native_bridge.dart';
import '../services/preferences_service.dart';
import '../widgets/dev_tools_panel.dart';
import '../widgets/paynux_brand.dart';
import 'setup_wizard_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  final _prefs = PreferencesService();
  bool _autoStart = false;
  bool _batteryOptimized = true;
  String _arch = '';
  String _prootPath = '';
  Map<String, dynamic> _status = {};
  bool _loading = true;
  bool _storageGranted = false;

  // Which collapsible sections are open (General starts open).
  final Set<String> _open = {'general'};
  final DevToolsController _devTools = DevToolsController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSettings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _devTools.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStoragePermission();
    }
  }

  Future<void> _refreshStoragePermission() async {
    try {
      final granted = await NativeBridge.hasStoragePermission();
      if (mounted) {
        setState(() => _storageGranted = granted);
      }
    } catch (_) {}
  }

  Future<void> _loadSettings() async {
    await _prefs.init();
    _autoStart = _prefs.autoStartGateway;

    try {
      final arch = await NativeBridge.getArch();
      final prootPath = await NativeBridge.getProotPath();
      final status = await NativeBridge.getBootstrapStatus();
      final batteryOptimized = await NativeBridge.isBatteryOptimized();
      final storageGranted = await NativeBridge.hasStoragePermission();

      setState(() {
        _batteryOptimized = batteryOptimized;
        _storageGranted = storageGranted;
        _arch = arch;
        _prootPath = prootPath;
        _status = status;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  static const Color _muted = Color(0xFFB8C0CC);
  static const Color _divider = Color(0x1FFFFFFF);

  void _toggle(String id) {
    final opening = !_open.contains(id);
    setState(() {
      if (opening) {
        _open.add(id);
      } else {
        _open.remove(id);
      }
    });
    // Install status is only read when the card is opened.
    if (opening && id == 'dev') _devTools.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final hermesOk = _status['hermesInstalled'] == true;
    final rootfsOk = _status['rootfsExists'] == true;

    return PayNuxBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: const PayNuxAppBarTitle('Settings'),
          bottom: const PayNuxAppBarLine(),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _collapsible(
                    id: 'general',
                    icon: Icons.tune,
                    title: 'General',
                    subtitle:
                        'Auto-start ${_autoStart ? 'on' : 'off'} • Battery • Storage',
                    body: _rows([
                      _row(
                        icon: Icons.play_circle_outline,
                        title: 'Auto-start gateway',
                        subtitle: 'Start the gateway when the app opens',
                        trailing: Switch(
                          value: _autoStart,
                          activeTrackColor: AppColors.brandOrange,
                          onChanged: _setAutoStart,
                        ),
                        onTap: () => _setAutoStart(!_autoStart),
                      ),
                      _row(
                        icon: Icons.battery_alert,
                        title: 'Battery optimization',
                        subtitle: _batteryOptimized
                            ? 'Optimized (may kill background sessions)'
                            : 'Unrestricted (recommended)',
                        trailing: _statusIcon(!_batteryOptimized),
                        onTap: () async {
                          await NativeBridge.requestBatteryOptimization();
                          final optimized =
                              await NativeBridge.isBatteryOptimized();
                          setState(() => _batteryOptimized = optimized);
                        },
                      ),
                      _row(
                        icon: Icons.sd_storage,
                        title: 'Shared storage',
                        subtitle: _storageGranted
                            ? 'Granted'
                            : 'Not granted, tap to enable',
                        trailing: _statusIcon(_storageGranted),
                        onTap: () async {
                          await NativeBridge.requestStoragePermission();
                          final granted =
                              await NativeBridge.hasStoragePermission();
                          setState(() => _storageGranted = granted);
                        },
                      ),
                    ]),
                  ),
                  _collapsible(
                    id: 'dev',
                    icon: Icons.code,
                    title: 'Developer tools',
                    subtitle: 'Core tools + 4 optional toolchains',
                    body: DevToolsPanel(controller: _devTools),
                  ),
                  _collapsible(
                    id: 'system',
                    icon: Icons.memory,
                    title: 'System',
                    subtitle:
                        '${_arch.isEmpty ? '-' : _arch} • Hermes ${hermesOk ? 'installed' : 'not installed'}',
                    body: _rows([
                      _infoRow('Architecture', _arch),
                      _infoRow('PRoot', _prootPath, small: true),
                      _infoRow(
                        'Rootfs',
                        rootfsOk ? 'Installed' : 'Not installed',
                        valueColor: rootfsOk
                            ? AppColors.statusGreen
                            : AppColors.statusAmber,
                      ),
                      _infoRow('Python', 'Managed by Hermes (uv)'),
                      _infoRow(
                        'Hermes Engine',
                        hermesOk ? 'Installed' : 'Not installed',
                        valueColor: hermesOk
                            ? AppColors.statusGreen
                            : AppColors.statusAmber,
                      ),
                    ]),
                  ),
                  _collapsible(
                    id: 'maintenance',
                    icon: Icons.build_circle_outlined,
                    title: 'Maintenance',
                    subtitle: 'Snapshot backup • Re-run setup',
                    body: _rows([
                      _row(
                        icon: Icons.upload_file,
                        title: 'Export snapshot',
                        subtitle: 'Backup config to Downloads',
                        trailing: _chevron,
                        onTap: _exportSnapshot,
                      ),
                      _row(
                        icon: Icons.download,
                        title: 'Import snapshot',
                        subtitle: 'Restore config from backup',
                        trailing: _chevron,
                        onTap: _importSnapshot,
                      ),
                      _row(
                        icon: Icons.build,
                        title: 'Re-run setup',
                        subtitle: 'Reinstall or repair the environment',
                        trailing: _chevron,
                        onTap: () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => const SetupWizardScreen(),
                          ),
                        ),
                      ),
                    ]),
                  ),
                  _collapsible(
                    id: 'about',
                    icon: Icons.info_outline,
                    title: 'About',
                    subtitle: 'v${AppConstants.version} • ${AppConstants.license}',
                    body: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                      child: Row(
                        children: [
                          Image.asset(
                            'assets/paynux_logo.png',
                            width: 32,
                            height: 32,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PayNux Agent',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Powered by Hermes',
                                  style: TextStyle(fontSize: 12, color: _muted),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'GitHub (${AppConstants.githubUrl})',
                            icon: const Icon(Icons.code, size: 20),
                            color: Colors.white70,
                            onPressed: () => launchUrl(
                              Uri.parse(AppConstants.githubUrl),
                              mode: LaunchMode.externalApplication,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Contact (${AppConstants.authorEmail})',
                            icon: const Icon(Icons.email_outlined, size: 20),
                            color: Colors.white70,
                            onPressed: () => launchUrl(
                              Uri.parse('mailto:${AppConstants.authorEmail}'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  void _setAutoStart(bool value) {
    setState(() => _autoStart = value);
    _prefs.autoStartGateway = value;
  }

  static const Widget _chevron =
      Icon(Icons.chevron_right, size: 20, color: _muted);

  Widget _statusIcon(bool ok) => Icon(
        ok ? Icons.check_circle : Icons.warning_amber_rounded,
        size: 22,
        color: ok ? AppColors.statusGreen : AppColors.statusAmber,
      );

  /// Collapsible card: header (icon, title, summary, chevron) + body.
  Widget _collapsible({
    required String id,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget body,
  }) {
    final open = _open.contains(id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PayNuxGlassCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Material(
            color: Colors.transparent,
            child: Column(
              children: [
                InkWell(
                  onTap: () => _toggle(id),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2B1F1B),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(icon,
                              size: 20, color: AppColors.brandOrange),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12, color: _muted),
                              ),
                            ],
                          ),
                        ),
                        AnimatedRotation(
                          turns: open ? 0.5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: const Icon(Icons.expand_more, color: _muted),
                        ),
                      ],
                    ),
                  ),
                ),
                if (open) ...[
                  const Divider(height: 1, thickness: 1, color: _divider),
                  body,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Rows separated by thin dividers.
  Widget _rows(List<Widget> rows) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) {
        children.add(const Divider(height: 1, thickness: 1, color: _divider));
      }
      children.add(rows[i]);
    }
    return Column(children: children);
  }

  Widget _row({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.brandOrange),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(
    String label,
    String value, {
    Color valueColor = Colors.white,
    bool small = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: _muted),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: 'DejaVuSansMono',
                fontSize: small ? 10.5 : 12,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<String> _getSnapshotPath() async {
    final hasPermission = await NativeBridge.hasStoragePermission();
    if (hasPermission) {
      final sdcard = await NativeBridge.getExternalStoragePath();
      final downloadDir = Directory('$sdcard/Download');
      if (!await downloadDir.exists()) {
        await downloadDir.create(recursive: true);
      }
      return '$sdcard/Download/paynux-snapshot.json';
    }
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/paynux-snapshot.json';
  }

  Future<void> _exportSnapshot() async {
    try {
      final hermesConfig = await NativeBridge.readRootfsFile('root/.hermes/config.yaml');
      final snapshot = {
        'version': AppConstants.version,
        'timestamp': DateTime.now().toIso8601String(),
        'hermesConfig': hermesConfig,
        'autoStart': _prefs.autoStartGateway,
      };
      final path = await _getSnapshotPath();
      await File(path).writeAsString(const JsonEncoder.withIndent('  ').convert(snapshot));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Snapshot saved to $path')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  Future<void> _importSnapshot() async {
    try {
      final path = await _getSnapshotPath();
      final file = File(path);
      if (!await file.exists()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No snapshot found at $path')),
        );
        return;
      }
      final content = await file.readAsString();
      final snapshot = jsonDecode(content) as Map<String, dynamic>;
      final hermesConfig = snapshot['hermesConfig'] as String?;
      if (hermesConfig != null) {
        await NativeBridge.writeRootfsFile('root/.hermes/config.yaml', hermesConfig);
      }
      if (snapshot['autoStart'] != null) {
        _prefs.autoStartGateway = snapshot['autoStart'] as bool;
      }
      await _loadSettings();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Snapshot restored successfully. Restart the gateway to apply.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }
}
