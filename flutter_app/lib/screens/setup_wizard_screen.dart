import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../app.dart';
import '../models/setup_log.dart';
import '../providers/setup_provider.dart';
import '../widgets/setup_spinner.dart';
import '../widgets/setup_terminal_panel.dart';
import 'dashboard_screen.dart';

class SetupWizardScreen extends StatelessWidget {
  const SetupWizardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(1.0, -1.0),
            radius: 1.3,
            colors: [Color(0xFF3A0F0A), AppColors.darkBg],
          ),
        ),
        child: SafeArea(
          child: Consumer<SetupProvider>(
            builder: (context, provider, _) => _Body(provider: provider),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final SetupProvider provider;
  const _Body({required this.provider});

  static String _mmss(Duration d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final status = provider.status;
    final state = provider.state;
    final running = status == SetupRunStatus.running;

    String title;
    String subtitle;
    switch (status) {
      case SetupRunStatus.idle:
        title = 'Siap memulai setup';
        subtitle = 'Membutuhkan ±500MB penyimpanan dan koneksi internet.';
        break;
      case SetupRunStatus.running:
        title = 'Setup sedang berjalan...';
        subtitle = 'Mohon tunggu, proses ini mungkin membutuhkan beberapa menit.';
        break;
      case SetupRunStatus.completed:
        title = 'Setup selesai';
        subtitle = 'PayNux Agent siap dijalankan.';
        break;
      case SetupRunStatus.failed:
        title = 'Setup gagal';
        subtitle = 'Periksa log di bawah, lalu coba lagi.';
        break;
      case SetupRunStatus.cancelled:
        title = 'Setup dibatalkan';
        subtitle = 'Kemajuan tersimpan. Setup bisa dilanjutkan.';
        break;
    }

    final overall = provider.overallProgress;
    final stageText = switch (status) {
      SetupRunStatus.idle => 'Belum dimulai',
      SetupRunStatus.running =>
        state.message.isEmpty ? 'Menyiapkan...' : state.message,
      SetupRunStatus.completed => 'Semua tahap selesai',
      SetupRunStatus.failed => 'Berhenti karena error',
      SetupRunStatus.cancelled => 'Dibatalkan pengguna',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          const _BrandHeader(),
          const SizedBox(height: 12),
          // Setup Hermes header card
          _GlassCard(
            child: Row(
              children: [
                const Icon(Icons.settings_suggest_rounded,
                    size: 38, color: AppColors.brandOrange),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: const [
                            TextSpan(text: 'Setup '),
                            TextSpan(
                              text: 'Hermes',
                              style: TextStyle(color: AppColors.brandOrange),
                            ),
                          ],
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Menyiapkan environment dan komponen PayNux-Agent…',
                        style: TextStyle(fontSize: 12, color: Color(0xFFB8C0CC)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Status card: spinner + LIVE + progress
          _GlassCard(
            glow: running,
            child: Column(
              children: [
                Row(
                  children: [
                    SetupSpinner(status: status, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: GoogleFonts.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB8C0CC),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        SetupLiveChip(status: status),
                        if (status != SetupRunStatus.idle) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.schedule,
                                  size: 14, color: Color(0xFFB8C0CC)),
                              const SizedBox(width: 4),
                              Text(
                                _mmss(provider.elapsed),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFB8C0CC),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _ProgressBar(value: overall, running: running)),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 44,
                      child: Text(
                        overall == null
                            ? (running ? '…' : '0%')
                            : '${(overall * 100).floor()}%',
                        textAlign: TextAlign.right,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brandOrange,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Mini terminal (takes remaining space)
          const Expanded(child: SetupTerminalPanel()),
          if (status == SetupRunStatus.failed) ...[
            const SizedBox(height: 10),
            _ErrorCard(provider: provider),
          ],
          const SizedBox(height: 10),
          // Current stage
          _GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 22, color: AppColors.brandOrange),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tahap saat ini:',
                        style: TextStyle(fontSize: 11, color: Color(0xFFB8C0CC)),
                      ),
                      Text(
                        stageText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brandOrange,
                        ),
                      ),
                    ],
                  ),
                ),
                Text.rich(
                  TextSpan(
                    children: const [
                      TextSpan(text: 'Powered by '),
                      TextSpan(
                        text: 'PayNux',
                        style: TextStyle(
                          color: AppColors.brandOrange,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 11, color: Color(0xFFB8C0CC)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Actions(provider: provider),
        ],
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset('assets/paynux_logo.png', width: 52, height: 52),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: const [
                    TextSpan(text: 'Pay'),
                    TextSpan(
                      text: 'Nux',
                      style: TextStyle(color: AppColors.brandOrange),
                    ),
                    TextSpan(
                      text: ' Agent',
                      style: TextStyle(fontSize: 18),
                    ),
                  ],
                ),
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  color: Colors.white,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Smart Agent • Always Online',
                style: TextStyle(fontSize: 12, color: Color(0xFFB8C0CC)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  final bool glow;
  final EdgeInsets padding;

  const _GlassCard({
    required this.child,
    this.glow = false,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.panelBg.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.brandOrange.withValues(alpha: glow ? 0.8 : 0.35),
        ),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: AppColors.brandRed.withValues(alpha: 0.25),
                  blurRadius: 18,
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final double? value;
  final bool running;
  const _ProgressBar({required this.value, required this.running});

  @override
  Widget build(BuildContext context) {
    // Unknown progress while running: indeterminate bar.
    if (value == null && running) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: const LinearProgressIndicator(
          minHeight: 10,
          color: AppColors.brandOrange,
          backgroundColor: Color(0xFF1B212B),
        ),
      );
    }
    final v = (value ?? 0).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, c) => Stack(
        children: [
          Container(
            height: 10,
            decoration: BoxDecoration(
              color: const Color(0xFF1B212B),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 10,
            width: c.maxWidth * v,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.brandAmber, AppColors.brandOrange, AppColors.brandRed],
              ),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final SetupProvider provider;
  const _ErrorCard({required this.provider});

  @override
  Widget build(BuildContext context) {
    final lines = provider.lastLines(6);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 170),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.statusRed.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.statusRed.withValues(alpha: 0.6)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline,
                      size: 18, color: AppColors.statusRed),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      provider.state.error ?? 'Terjadi error yang tidak diketahui',
                      style: const TextStyle(fontSize: 12.5, color: Colors.white),
                    ),
                  ),
                ],
              ),
              if (lines.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text(
                  'Log terakhir:',
                  style: TextStyle(fontSize: 11, color: Color(0xFFB8C0CC)),
                ),
                const SizedBox(height: 4),
                for (final l in lines)
                  Text(
                    l.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'DejaVuSansMono',
                      fontSize: 11,
                      color: Color(0xFFFF8A65),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  final SetupProvider provider;
  const _Actions({required this.provider});

  void _goToDashboard(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (provider.status) {
      case SetupRunStatus.running:
        return SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _confirmCancel(context),
            icon: const Icon(Icons.stop_circle_outlined),
            label: const Text('Batalkan Setup'),
          ),
        );
      case SetupRunStatus.completed:
        return SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => _goToDashboard(context),
            icon: const Icon(Icons.arrow_forward),
            label: const Text('Buka Dashboard'),
          ),
        );
      case SetupRunStatus.idle:
      case SetupRunStatus.failed:
      case SetupRunStatus.cancelled:
        final first = provider.status == SetupRunStatus.idle;
        return SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: provider.isRunning ? null : () => provider.runSetup(),
            icon: Icon(first ? Icons.download : Icons.refresh),
            label: Text(first ? 'Mulai Setup' : 'Coba Lagi / Lanjutkan'),
          ),
        );
    }
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan setup?'),
        content: const Text(
          'Proses yang sedang berjalan akan dihentikan. Kemajuan yang sudah selesai tetap tersimpan dan bisa dilanjutkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Lanjutkan Setup'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (ok == true) await provider.cancel();
  }
}
