import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app.dart';
import '../models/setup_log.dart';
import '../services/dev_tools_controller.dart';
import 'setup_terminal_panel.dart' show SetupLogView;

const Color _muted = Color(0xFFB8C0CC);
const Color _divider = Color(0x1FFFFFFF);

String _mmss(Duration d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
}

Future<void> _copyLog(BuildContext context, DevToolsController c) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  await Clipboard.setData(ClipboardData(text: c.logText));
  messenger?.showSnackBar(
    const SnackBar(
      content: Text('Log copied'),
      duration: Duration(seconds: 2),
    ),
  );
}

/// Body of the "Developer tools" card: toolchain list with Install / Remove
/// and a live mini terminal while a command runs.
class DevToolsPanel extends StatelessWidget {
  final DevToolsController controller;
  const DevToolsPanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Text(
                'Git, curl, wget and Python 3 are included.',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: _divider),
            _infoRow(
              'Python',
              'python3, pip and venv (managed by Hermes)',
              const Text(
                'Included',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
            ),
            for (final spec in DevToolSpec.all) ...[
              const Divider(height: 1, thickness: 1, color: _divider),
              _toolRow(context, spec),
            ],
            if (controller.checkFailed)
              const Padding(
                padding: EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Text(
                  'Could not read install status. Is the rootfs installed?',
                  style: TextStyle(fontSize: 12, color: AppColors.statusAmber),
                ),
              ),
            if (controller.hasTerminal)
              Padding(
                padding: const EdgeInsets.all(12),
                child: _terminal(context),
              ),
          ],
        );
      },
    );
  }

  Widget _infoRow(String title, String subtitle, Widget trailing) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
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
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }

  Widget _toolRow(BuildContext context, DevToolSpec spec) {
    final busy = controller.busyId == spec.id;
    final anyBusy = controller.isBusy;
    final installed = controller.installed(spec.id);

    Widget trailing;
    if (busy) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.brandOrange,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            controller.busyAction == 'install' ? 'Installing…' : 'Removing…',
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
        ],
      );
    } else if (installed == null) {
      trailing = controller.checking
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.brandOrange,
              ),
            )
          : const Text('-', style: TextStyle(color: _muted));
    } else if (installed) {
      trailing = TextButton(
        onPressed: anyBusy ? null : () => _confirmRemove(context, spec),
        child: const Text(
          'Remove',
          style: TextStyle(
            color: Color(0xFFFF8A80),
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    } else {
      trailing = FilledButton(
        onPressed:
            anyBusy ? null : () => controller.run(spec, install: true),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: const Text('Install'),
      );
    }
    return _infoRow(spec.title, spec.subtitle, trailing);
  }

  Future<void> _confirmRemove(BuildContext context, DevToolSpec spec) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${spec.shortName}?'),
        content: Text('This removes: ${spec.packages.join(', ')}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.run(spec, install: false);
  }

  Widget _terminal(BuildContext context) {
    final status = controller.status;
    final running = status == SetupRunStatus.running;

    IconData icon;
    Color color;
    switch (status) {
      case SetupRunStatus.completed:
        icon = Icons.check_circle;
        color = AppColors.statusGreen;
        break;
      case SetupRunStatus.failed:
        icon = Icons.error;
        color = AppColors.statusRed;
        break;
      case SetupRunStatus.cancelled:
        icon = Icons.stop_circle;
        color = AppColors.statusGrey;
        break;
      case SetupRunStatus.running:
      case SetupRunStatus.idle:
        icon = Icons.terminal;
        color = AppColors.brandAmber;
        break;
    }

    void openFull() => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DevToolsLogScreen(controller: controller),
          ),
        );

    return Material(
      color: AppColors.terminalBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.brandOrange.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 240,
        child: InkWell(
          onTap: openFull,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 4, 2, 4),
                color: AppColors.panelBg,
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${controller.terminalTitle} • ${_mmss(controller.elapsed)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'DejaVuSansMono',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy log',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      color: Colors.white70,
                      onPressed: () => _copyLog(context, controller),
                    ),
                    IconButton(
                      tooltip: 'Expand',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.open_in_full_rounded, size: 18),
                      color: Colors.white70,
                      onPressed: openFull,
                    ),
                    if (running)
                      IconButton(
                        tooltip: 'Cancel',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.stop_circle_outlined, size: 20),
                        color: AppColors.statusRed,
                        onPressed: controller.cancel,
                      )
                    else
                      IconButton(
                        tooltip: 'Close',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 20),
                        color: Colors.white70,
                        onPressed: controller.dismiss,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: SetupLogView(
                    logs: controller.logs,
                    running: running,
                    emptyText: 'Waiting for output...',
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen view of the install/remove output.
class DevToolsLogScreen extends StatelessWidget {
  final DevToolsController controller;
  const DevToolsLogScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final running = controller.status == SetupRunStatus.running;
        return Scaffold(
          backgroundColor: AppColors.terminalBg,
          appBar: AppBar(
            backgroundColor: AppColors.panelBg,
            title: Text(
              controller.terminalTitle.isEmpty
                  ? 'PayNux Terminal'
                  : controller.terminalTitle,
              style: const TextStyle(fontSize: 16),
            ),
            actions: [
              IconButton(
                tooltip: 'Copy log',
                icon: const Icon(Icons.copy_rounded),
                onPressed: controller.logCount == 0
                    ? null
                    : () => _copyLog(context, controller),
              ),
              if (running)
                IconButton(
                  tooltip: 'Cancel',
                  icon: const Icon(Icons.stop_circle_outlined),
                  color: AppColors.statusRed,
                  onPressed: controller.cancel,
                ),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SetupLogView(
                logs: controller.logs,
                running: running,
                fontSize: 12.5,
              ),
            ),
          ),
        );
      },
    );
  }
}
