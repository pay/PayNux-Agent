import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app.dart';
import '../models/setup_log.dart';
import '../providers/setup_provider.dart';

const String _mono = 'DejaVuSansMono';

Color _kindColor(SetupLogKind kind) {
  switch (kind) {
    case SetupLogKind.command:
      return AppColors.brandAmber;
    case SetupLogKind.stderr:
      return const Color(0xFFFF8A65);
    case SetupLogKind.success:
      return AppColors.statusGreen;
    case SetupLogKind.error:
      return AppColors.statusRed;
    case SetupLogKind.info:
    case SetupLogKind.stdout:
      return const Color(0xFFE5E7EB);
  }
}

Future<void> copySetupLog(BuildContext context, SetupProvider provider) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  await Clipboard.setData(ClipboardData(text: provider.logText));
  messenger?.showSnackBar(
    const SnackBar(
      content: Text('Log copied to clipboard'),
      duration: Duration(seconds: 2),
    ),
  );
}

/// Live, auto-scrolling log list. Sticks to the last line unless the user
/// scrolls up; a "ke bawah" chip jumps back to the end.
class SetupLogView extends StatefulWidget {
  final List<SetupLogLine> logs;
  final bool running;
  final String emptyText;
  final double fontSize;

  const SetupLogView({
    super.key,
    required this.logs,
    required this.running,
    this.emptyText = 'Waiting for the process to start...',
    this.fontSize = 12,
  });

  @override
  State<SetupLogView> createState() => _SetupLogViewState();
}

class _SetupLogViewState extends State<SetupLogView> {
  final ScrollController _scroll = ScrollController();
  bool _stick = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final atEnd =
          _scroll.position.pixels >= _scroll.position.maxScrollExtent - 24;
      if (atEnd != _stick) setState(() => _stick = atEnd);
    });
    _jumpToEndSoon();
  }

  @override
  void didUpdateWidget(covariant SetupLogView old) {
    super.didUpdateWidget(old);
    if (_stick) _jumpToEndSoon();
  }

  void _jumpToEndSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logs = widget.logs;
    if (logs.isEmpty) {
      return Align(
        alignment: Alignment.topLeft,
        child: Text(
          widget.emptyText,
          style: TextStyle(
            fontFamily: _mono,
            fontSize: widget.fontSize,
            color: AppColors.mutedText,
          ),
        ),
      );
    }

    final extra = widget.running ? 1 : 0;
    return Stack(
      children: [
        ListView.builder(
          controller: _scroll,
          padding: EdgeInsets.zero,
          itemCount: logs.length + extra,
          itemBuilder: (context, i) {
            if (i >= logs.length) return const _BlinkingCursor();
            final line = logs[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '[${line.timeLabel}] ',
                      style: const TextStyle(color: AppColors.mutedText),
                    ),
                    TextSpan(
                      text: line.text,
                      style: TextStyle(
                        color: _kindColor(line.kind),
                        fontWeight: line.kind == SetupLogKind.command
                            ? FontWeight.w700
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
                style: TextStyle(
                  fontFamily: _mono,
                  fontSize: widget.fontSize,
                  height: 1.35,
                ),
              ),
            );
          },
        ),
        if (!_stick)
          Positioned(
            right: 0,
            bottom: 0,
            child: GestureDetector(
              onTap: () {
                setState(() => _stick = true);
                _jumpToEndSoon();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.brandOrange,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_downward, size: 14, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'Jump to end',
                      style: TextStyle(fontSize: 11, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _BlinkingCursor extends StatefulWidget {
  const _BlinkingCursor();

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _c,
      child: const Text(
        '▌',
        style: TextStyle(
          fontFamily: _mono,
          fontSize: 12,
          color: AppColors.brandOrange,
        ),
      ),
    );
  }
}

/// Mini terminal shown inside the setup screen. Tap to open the full-screen
/// log viewer.
class SetupTerminalPanel extends StatelessWidget {
  const SetupTerminalPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SetupProvider>();
    final running = provider.status == SetupRunStatus.running;

    return Material(
      color: AppColors.terminalBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.brandOrange.withValues(alpha: 0.55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SetupLogScreen()),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              color: AppColors.panelBg,
              child: Row(
                children: [
                  const Icon(Icons.terminal,
                      size: 16, color: AppColors.brandAmber),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'PAYNUX TERMINAL • OUTPUT REAL-TIME',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: _mono,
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
                    onPressed:
                        provider.logCount == 0 ? null : () => copySetupLog(context, provider),
                  ),
                  IconButton(
                    tooltip: 'Expand',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.open_in_full_rounded, size: 18),
                    color: Colors.white70,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SetupLogScreen()),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SetupLogView(
                  logs: provider.logs,
                  running: running,
                  emptyText: provider.status == SetupRunStatus.idle
                      ? r'$ ready. Press "Start Setup" to begin.'
                      : 'Waiting for output...',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen log viewer (opened by tapping the mini terminal).
class SetupLogScreen extends StatelessWidget {
  const SetupLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SetupProvider>();
    final running = provider.status == SetupRunStatus.running;

    return Scaffold(
      backgroundColor: AppColors.terminalBg,
      appBar: AppBar(
        backgroundColor: AppColors.panelBg,
        title: const Text(
          'PayNux Terminal',
          style: TextStyle(fontSize: 16),
        ),
        actions: [
          if (running)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Center(child: _LiveDot()),
            ),
          IconButton(
            tooltip: 'Copy log',
            icon: const Icon(Icons.copy_rounded),
            onPressed:
                provider.logCount == 0 ? null : () => copySetupLog(context, provider),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SetupLogView(
            logs: provider.logs,
            running: running,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeTransition(
          opacity: _c,
          child: Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: AppColors.statusRed,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 6),
        const Text(
          'LIVE',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// Pulsing "● LIVE" pill used in the setup status card.
class SetupLiveChip extends StatelessWidget {
  final SetupRunStatus status;
  const SetupLiveChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    String label;
    Color color;
    switch (status) {
      case SetupRunStatus.running:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.statusRed.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.statusRed.withValues(alpha: 0.7)),
          ),
          child: const _LiveDot(),
        );
      case SetupRunStatus.completed:
        label = 'DONE';
        color = AppColors.statusGreen;
        break;
      case SetupRunStatus.failed:
        label = 'FAILED';
        color = AppColors.statusRed;
        break;
      case SetupRunStatus.cancelled:
        label = 'CANCELLED';
        color = AppColors.statusGrey;
        break;
      case SetupRunStatus.idle:
        label = 'READY';
        color = AppColors.brandAmber;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
