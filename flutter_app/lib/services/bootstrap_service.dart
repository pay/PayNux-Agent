import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show PlatformException;
import '../constants.dart';
import '../models/setup_log.dart';
import '../models/setup_state.dart';
import 'native_bridge.dart';

/// Marker files under `<filesDir>/setup_state` so a failed or interrupted setup
/// resumes at the failed step instead of starting over.
class _Checkpoints {
  _Checkpoints(String filesDir) : dir = Directory('$filesDir/setup_state');

  final Directory dir;

  static const rootfs = 'rootfs';
  static const packages = 'packages';
  static const hermesClone = 'hermes_clone';
  static const hermesDeps = 'hermes_deps';
  static const _all = [rootfs, packages, hermesClone, hermesDeps];

  File _f(String name) => File('${dir.path}/$name');

  bool has(String name) => _f(name).existsSync();

  Future<void> mark(String name) async {
    await dir.create(recursive: true);
    await _f(name).writeAsString(DateTime.now().toIso8601String());
  }

  /// Forget every step (used when the rootfs has to be rebuilt).
  Future<void> clearSteps() async {
    for (final n in _all) {
      final f = _f(n);
      if (f.existsSync()) await f.delete();
    }
  }

  /// While present, the native side reports the bootstrap as NOT complete.
  Future<void> markIncomplete() async {
    await dir.create(recursive: true);
    await _f('incomplete').writeAsString('1');
  }

  Future<void> markComplete() async {
    final f = _f('incomplete');
    if (f.existsSync()) await f.delete();
  }
}

class _SetupCancelled implements Exception {
  const _SetupCancelled();
}

typedef SetupLogCallback = void Function(
  SetupLogKind kind,
  String text, {
  bool progress,
});

class BootstrapService {
  final Dio _dio = Dio();
  bool _cancelled = false;
  CancelToken? _cancelToken;

  /// Stops the running setup: kills the active PRoot command, aborts the
  /// download and flags the native extraction to stop.
  Future<void> cancel() async {
    _cancelled = true;
    _cancelToken?.cancel('cancelled');
    try {
      await NativeBridge.cancelSetup();
    } catch (_) {}
  }

  void _checkCancelled() {
    if (_cancelled) throw const _SetupCancelled();
  }

  static String _shorten(String command) {
    final flat = command.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length > 140 ? '${flat.substring(0, 137)}...' : flat;
  }

  void _updateSetupNotification(String text, {int progress = -1}) {
    try {
      NativeBridge.updateSetupNotification(text, progress: progress);
    } catch (_) {}
  }

  void _stopSetupService() {
    try {
      NativeBridge.stopSetupService();
    } catch (_) {}
  }

  Future<SetupState> checkStatus() async {
    try {
      final complete = await NativeBridge.isBootstrapComplete();
      if (complete) {
        return const SetupState(
          step: SetupStep.complete,
          progress: 1.0,
          message: 'Setup complete',
        );
      }
      return const SetupState(
        step: SetupStep.checkingStatus,
        progress: 0.0,
        message: 'Setup required',
      );
    } catch (e) {
      return SetupState(
        step: SetupStep.error,
        error: 'Failed to check status: $e',
      );
    }
  }

  /// Repair CUA runtime libraries on an already-bootstrapped rootfs.
  /// Uses the existing PRoot command path; never patches the driver binary.
  Future<void> ensureRuntimeDependencies({bool hermesChecks = true}) async {
    // Fast path: once verified, skip the 3-4 PRoot launches on every terminal
    // open. Kept outside setup_state/ on purpose (see isBootstrapComplete).
    final filesDir = await NativeBridge.getFilesDir();
    final doneMarker = File('$filesDir/runtime_deps_ok');
    if (hermesChecks == false && doneMarker.existsSync()) return;

    await NativeBridge.runInProot(
      r'if [ ! -f /root/.paynux_cua_deps_v1 ]; then '
      r'apt-get update -y && '
      r'apt-get install -y --no-install-recommends libx11-6 libxi6 libxkbcommon0 && '
      r'ldconfig && touch /root/.paynux_cua_deps_v1; fi',
      timeout: 900,
    );
    await NativeBridge.runInProot(
      "ldconfig -p | grep -q 'libX11.so.6' && "
      "ldconfig -p | grep -q 'libXi.so.6' && "
      "ldconfig -p | grep -q 'libxkbcommon.so.0'",
      timeout: 120,
    );
    if (hermesChecks) {
      // Hermes CLI is optional for opening a terminal. Only run PM checks
      // when the active rootfs actually provides the executable; otherwise
      // a missing `hermes` exits 127 and aborts shell startup.
      await NativeBridge.runInProot(
        r'export PATH="$HOME/.hermes/bin:$PATH"; '
        r'if command -v hermes >/dev/null 2>&1 || [ -x /root/.hermes/bin/hermes ]; then '
        r'cd /root/hermes-agent && hermes pm doctor && hermes pm install cua-driver; '
        r'else echo "hermes CLI not installed; skipping PM verification"; fi',
        timeout: 900,
      );
    }
    await NativeBridge.runInProot(
      r'DRV=$(command -v cua-driver || true); '
      r'[ -n "$DRV" ] || exit 0; '
      r'ldd "$DRV" | grep -q "not found" && exit 1 || exit 0',
      timeout: 120,
    );
    try {
      await doneMarker.writeAsString('1');
    } catch (_) {}
  }

  /// Streamed download with HTTP Range resume. A partial file from an earlier
  /// attempt is continued instead of re-downloaded.
  Future<void> _downloadWithResume(
    String url,
    String path,
    void Function(int received, int total) onProgress,
  ) async {
    final file = File(path);
    await file.parent.create(recursive: true);

    for (var attempt = 0; attempt < 2; attempt++) {
      _checkCancelled();
      final start = file.existsSync() ? file.lengthSync() : 0;
      final resp = await _dio.get<ResponseBody>(
        url,
        cancelToken: _cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          headers: start > 0 ? {'range': 'bytes=$start-'} : null,
          validateStatus: (s) => s == 200 || s == 206 || s == 416,
        ),
      );
      final status = resp.statusCode;

      if (status == 416) {
        // Range not satisfiable: either the file is already complete or the
        // partial file is stale.
        await resp.data!.stream.drain<void>();
        final total = _totalFromContentRange(resp.headers.value('content-range'));
        if (total != null && total == start) return;
        if (file.existsSync()) await file.delete();
        continue;
      }

      final resumed = status == 206;
      final int? expected = resumed
          ? _totalFromContentRange(resp.headers.value('content-range'))
          : int.tryParse(resp.headers.value('content-length') ?? '');
      final base = resumed ? start : 0;

      final sink = file.openWrite(mode: resumed ? FileMode.append : FileMode.write);
      var received = 0;
      try {
        await for (final chunk in resp.data!.stream) {
          if (_cancelled) throw const _SetupCancelled();
          sink.add(chunk);
          received += chunk.length;
          onProgress(base + received, expected ?? 0);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (expected != null && file.lengthSync() != expected) {
        throw Exception(
          'Download incomplete (${file.lengthSync()} / $expected bytes). Run setup again to resume.',
        );
      }
      return;
    }
    throw Exception('Could not resume download; please run setup again.');
  }

  int? _totalFromContentRange(String? header) {
    if (header == null) return null;
    final slash = header.lastIndexOf('/');
    if (slash < 0) return null;
    return int.tryParse(header.substring(slash + 1).trim());
  }

  Future<void> runFullSetup({
    required void Function(SetupState) onProgress,
    SetupLogCallback? onLog,
  }) async {
    _cancelled = false;
    _cancelToken = CancelToken();

    void log(SetupLogKind kind, String text, {bool progress = false}) {
      try {
        onLog?.call(kind, text, progress: progress);
      } catch (_) {}
    }

    void emit(
      SetupStep step,
      String message, {
      double progress = 0.0,
      required double overall,
    }) {
      onProgress(SetupState(
        step: step,
        progress: progress,
        message: message,
        overall: overall,
      ));
    }

    /// Runs one PRoot command with live stdout/stderr streaming.
    Future<String> sh(String command, {int timeout = 900}) async {
      _checkCancelled();
      log(SetupLogKind.command, '\$ ${_shorten(command)}');
      final out = await NativeBridge.runInProot(
        command,
        timeout: timeout,
        stream: true,
      );
      _checkCancelled();
      return out;
    }

    try {
      try {
        await NativeBridge.startSetupService();
      } catch (_) {}

      log(SetupLogKind.info, 'Memulai setup PayNux Agent...');
      emit(SetupStep.checkingStatus, 'Menyiapkan direktori...', overall: 0.02);
      _updateSetupNotification('Setting up directories...', progress: 2);
      try {
        await NativeBridge.setupDirs();
      } catch (_) {}
      // Mandatory DNS setup before any PRoot-based bootstrap step.
      log(SetupLogKind.info, 'Mengonfigurasi DNS...');
      await NativeBridge.ensureDnsConfig();
      _checkCancelled();

      final arch = await NativeBridge.getArch();
      final rootfsUrl = AppConstants.getRootfsUrl(arch);
      final filesDir = await NativeBridge.getFilesDir();
      final cp = _Checkpoints(filesDir);
      await cp.markIncomplete();
      log(SetupLogKind.success, 'Environment Android: OK (arsitektur $arch)');

      final tarPath = '$filesDir/tmp/ubuntu-rootfs.tar.gz';
      final bashPath = '$filesDir/rootfs/ubuntu/bin/bash';

      // ---- 1. Rootfs (download + extract) --------------------------------
      final rootfsReusable =
          cp.has(_Checkpoints.rootfs) && File(bashPath).existsSync();
      if (rootfsReusable) {
        log(SetupLogKind.success,
            'Rootfs sudah terpasang, melewati unduhan dan ekstraksi');
        emit(SetupStep.extractingRootfs, 'Rootfs sudah terpasang',
            progress: 1.0, overall: 0.45);
      } else {
        // A rebuilt rootfs invalidates every later step.
        await cp.clearSteps();

        _updateSetupNotification('Downloading Ubuntu rootfs...', progress: 5);
        log(SetupLogKind.info, 'Mengunduh rootfs Ubuntu...');
        log(SetupLogKind.command, '\$ GET $rootfsUrl');
        emit(SetupStep.downloadingRootfs, 'Mengunduh rootfs Ubuntu...',
            overall: 0.05);
        var lastLoggedPct = -1;
        await _downloadWithResume(rootfsUrl, tarPath, (received, total) {
          if (total > 0) {
            final progress = received / total;
            final mb = (received / 1024 / 1024).toStringAsFixed(1);
            final totalMb = (total / 1024 / 1024).toStringAsFixed(1);
            final pct = (progress * 100).floor();
            final notifProgress = 5 + (progress * 25).round();
            _updateSetupNotification('Downloading rootfs: $mb / $totalMb MB',
                progress: notifProgress);
            if (pct != lastLoggedPct && (pct % 2 == 0 || pct == 100)) {
              lastLoggedPct = pct;
              log(SetupLogKind.stdout,
                  'Mengunduh rootfs: $mb MB / $totalMb MB ($pct%)',
                  progress: true);
            }
            emit(SetupStep.downloadingRootfs,
                'Mengunduh: $mb MB / $totalMb MB',
                progress: progress, overall: 0.05 + progress * 0.25);
          }
        });
        log(SetupLogKind.success, 'Unduhan rootfs selesai');

        _checkCancelled();
        _updateSetupNotification('Extracting rootfs...', progress: 30);
        log(SetupLogKind.info,
            'Mengekstrak rootfs (ini bisa memakan waktu beberapa menit)...');
        emit(SetupStep.extractingRootfs, 'Mengekstrak rootfs...',
            overall: 0.30);
        final extractWatch = Stopwatch()..start();
        final heartbeat = Timer.periodic(const Duration(seconds: 15), (_) {
          log(SetupLogKind.info,
              'Masih mengekstrak... (${extractWatch.elapsed.inSeconds} dtk)');
        });
        try {
          await NativeBridge.extractRootfs(tarPath);
        } catch (e) {
          // A corrupt archive must not be "resumed" forever: drop it so the
          // next attempt downloads a fresh copy (but keep it when the user
          // just cancelled).
          if (!_cancelled) {
            try {
              final t = File(tarPath);
              if (t.existsSync()) await t.delete();
            } catch (_) {}
          }
          rethrow;
        } finally {
          heartbeat.cancel();
        }
        await cp.mark(_Checkpoints.rootfs);
        log(SetupLogKind.success, 'Rootfs berhasil diekstrak');
        emit(SetupStep.extractingRootfs, 'Rootfs berhasil diekstrak',
            progress: 1.0, overall: 0.45);
      }

      // ---- 2. Base packages (only what is needed to fetch Hermes) ----------
      if (cp.has(_Checkpoints.packages)) {
        log(SetupLogKind.success, 'Paket dasar sudah terpasang');
        emit(SetupStep.installingHermesAgent, 'Paket dasar sudah terpasang',
            progress: 0.2, overall: 0.60);
      } else {
        _updateSetupNotification('Fixing rootfs permissions...', progress: 45);
        log(SetupLogKind.info, 'Memperbaiki izin rootfs...');
        emit(SetupStep.installingHermesAgent, 'Memperbaiki izin rootfs...',
            overall: 0.45);
        await sh(
          'chmod -R 755 /usr/bin /usr/sbin /bin /sbin '
          '/usr/local/bin /usr/local/sbin 2>/dev/null; '
          'chmod -R +x /usr/lib/apt/ /usr/lib/dpkg/ /usr/libexec/ '
          '/var/lib/dpkg/info/ /usr/share/debconf/ 2>/dev/null; '
          'chmod 755 /lib/*/ld-linux-*.so* /usr/lib/*/ld-linux-*.so* 2>/dev/null; '
          'mkdir -p /var/lib/dpkg/updates /var/lib/dpkg/triggers; '
          'echo permissions_fixed',
        );

        _updateSetupNotification('Updating package lists...', progress: 50);
        log(SetupLogKind.info, 'Memperbarui daftar paket...');
        emit(SetupStep.installingHermesAgent, 'Memperbarui daftar paket...',
            progress: 0.05, overall: 0.50);
        await sh('apt-get update -y');

        _updateSetupNotification('Installing git...', progress: 58);
        log(SetupLogKind.info, 'Memasang git dan paket dasar...');
        emit(SetupStep.installingHermesAgent, 'Memasang git dan paket dasar...',
            progress: 0.1, overall: 0.55);
        await sh(
          'ln -sf /usr/share/zoneinfo/Etc/UTC /etc/localtime && '
          'echo "Etc/UTC" > /etc/timezone',
        );
        await sh(
          'apt-get install -y --no-install-recommends '
          'ca-certificates git curl wget',
        );
        await cp.mark(_Checkpoints.packages);
        log(SetupLogKind.success, 'Paket dasar terpasang');
      }

      // ---- 3. Hermes Agent and runtime dependencies ----------------------
      final runPy =
          File('$filesDir/rootfs/ubuntu/root/hermes-agent/gateway/run.py');
      if (cp.has(_Checkpoints.hermesClone) && runPy.existsSync()) {
        log(SetupLogKind.success, 'Hermes Agent sudah di-clone');
        emit(SetupStep.installingHermesAgent, 'Hermes Agent sudah di-clone',
            progress: 0.65, overall: 0.72);
      } else {
        _updateSetupNotification('Cloning Hermes Agent...', progress: 65);
        log(SetupLogKind.info, 'Meng-clone repositori Hermes Agent...');
        emit(SetupStep.installingHermesAgent,
            'Meng-clone repositori Hermes Agent...',
            progress: 0.3, overall: 0.60);
        await sh(
          'cd /root && '
          'rm -rf hermes-agent.clone.tmp && '
          'GIT_TERMINAL_PROMPT=0 git clone --depth 1 --progress '
          'https://github.com/nousresearch/hermes-agent.git hermes-agent.clone.tmp && '
          'if [ -d hermes-agent ]; then mv hermes-agent hermes-agent.previous; fi && '
          'if mv hermes-agent.clone.tmp hermes-agent; then '
          'rm -rf hermes-agent.previous; '
          'else [ ! -d hermes-agent.previous ] || mv hermes-agent.previous hermes-agent; exit 1; fi',
          timeout: 600,
        );
        // A fresh clone invalidates the previous Hermes runtime checkpoint.
        final deps = File('${cp.dir.path}/${_Checkpoints.hermesDeps}');
        if (deps.existsSync()) await deps.delete();
        await cp.mark(_Checkpoints.hermesClone);
        log(SetupLogKind.success, 'Hermes Agent berhasil di-clone');
      }

      // Trust the checkpoint only while the gateway's actual Python launcher
      // still works. This repairs missing or stale runtime installations.
      var runtimeReady = false;
      if (cp.has(_Checkpoints.hermesDeps)) {
        try {
          log(SetupLogKind.info, 'Memeriksa runtime Python yang ada...');
          await sh(
            'cd /root/hermes-agent && '
            'test -f gateway/run.py && '
            'test -x scripts/run-in-hermes-env && '
            'UV_LINK_MODE=copy scripts/run-in-hermes-env python --version',
            timeout: 120,
          );
          runtimeReady = true;
        } catch (e) {
          if (e is _SetupCancelled) rethrow;
          runtimeReady = false;
        }
      }

      if (!runtimeReady) {
        _updateSetupNotification('Installing Python runtime...', progress: 74);
        log(SetupLogKind.info, 'Memasang Python dan library runtime...');
        emit(SetupStep.installingHermesAgent,
            'Memasang Python dan library runtime...',
            progress: 0.72, overall: 0.72);

        await sh(
          'apt-get update -y && '
          'apt-get install -y --no-install-recommends '
          'python3 python3-venv python3-pip '
          'libx11-6 libxi6 libxkbcommon0 && '
          'ldconfig && touch /root/.paynux_cua_deps_v1',
          timeout: 1800,
        );
        log(SetupLogKind.success, 'Python terdeteksi dan terpasang');

        try {
          await File('$filesDir/runtime_deps_ok').writeAsString('1');
        } catch (_) {}

        _updateSetupNotification('Installing Hermes dependencies...',
            progress: 84);
        log(SetupLogKind.info, 'Memasang dependensi runtime Hermes Agent...');
        emit(SetupStep.installingHermesAgent,
            'Memasang dependensi runtime Hermes Agent...',
            progress: 0.82, overall: 0.84);

        await sh(
          'cd /root/hermes-agent && '
          'grep -q UV_LINK_MODE pm/index_config.py || '
          'sed -i \'/FORWARDED_UV_SETTINGS[[:space:]]*=/a\\    "UV_LINK_MODE",\' pm/index_config.py && '
          'UV_LINK_MODE=copy ./setup-hermes.sh --runtime-only',
          timeout: 1800,
        );
      }

      _updateSetupNotification('Verifying runtime...', progress: 96);
      log(SetupLogKind.info, 'Verifikasi Hermes Agent dan runtime Python...');
      emit(SetupStep.installingHermesAgent,
          'Verifikasi Hermes Agent dan runtime Python...',
          progress: 0.95, overall: 0.96);

      // Match the exact launcher and interpreter used by GatewayService.kt.
      await sh(
        'cd /root/hermes-agent && '
        'test -f gateway/run.py && '
        'test -x scripts/run-in-hermes-env && '
        'UV_LINK_MODE=copy scripts/run-in-hermes-env python --version',
        timeout: 120,
      );

      if (!cp.has(_Checkpoints.hermesDeps)) {
        await cp.mark(_Checkpoints.hermesDeps);
      }

      emit(SetupStep.installingHermesAgent, 'Hermes Agent terpasang',
          progress: 1.0, overall: 0.98);
      log(SetupLogKind.success, 'Hermes Agent terpasang');

      await cp.markComplete();

      _updateSetupNotification('Setup complete!', progress: 100);
      log(SetupLogKind.info, 'Mengonfigurasi Gateway...');
      emit(SetupStep.configuringEnvironment, 'Environment terkonfigurasi',
          progress: 1.0, overall: 1.0);

      _stopSetupService();
      log(SetupLogKind.success, 'Setup selesai. Agent siap dijalankan.');
      onProgress(const SetupState(
        step: SetupStep.complete,
        progress: 1.0,
        message: 'Setup selesai! Agent siap dijalankan.',
        overall: 1.0,
      ));
    } on _SetupCancelled {
      _stopSetupService();
      log(SetupLogKind.error, 'Setup dibatalkan oleh pengguna.');
      onProgress(const SetupState(
        step: SetupStep.cancelled,
        message: 'Setup dibatalkan',
      ));
    } on DioException catch (e) {
      _stopSetupService();
      if (_cancelled || CancelToken.isCancel(e)) {
        log(SetupLogKind.error, 'Setup dibatalkan oleh pengguna.');
        onProgress(const SetupState(
          step: SetupStep.cancelled,
          message: 'Setup dibatalkan',
        ));
        return;
      }
      final msg =
          'Unduhan gagal: ${e.message}. Jalankan ulang setup untuk melanjutkan.';
      log(SetupLogKind.error, msg);
      onProgress(SetupState(step: SetupStep.error, error: msg));
    } catch (e) {
      _stopSetupService();
      if (_cancelled) {
        log(SetupLogKind.error, 'Setup dibatalkan oleh pengguna.');
        onProgress(const SetupState(
          step: SetupStep.cancelled,
          message: 'Setup dibatalkan',
        ));
        return;
      }
      final detail = e is PlatformException ? (e.message ?? e.code) : '$e';
      final msg =
          'Setup gagal: $detail\nJalankan ulang setup untuk melanjutkan dari tahap ini.';
      log(SetupLogKind.error, msg);
      onProgress(SetupState(step: SetupStep.error, error: msg));
    }
  }
}
