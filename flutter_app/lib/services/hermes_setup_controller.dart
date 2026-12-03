import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import '../constants.dart';
import '../models/setup_log.dart';
import 'native_bridge.dart';

/// Status for the "Hermes Setup" card: is Hermes configured, plus a
/// read-only `hermes status` run shown in a mini terminal. The interactive
/// wizard itself stays a full-screen terminal.
class HermesSetupController extends ChangeNotifier {
  static const int maxLogLines = 400;

  static const String statusCommand =
      'cd /root/hermes-agent && export UV_LINK_MODE=copy && '
      'exec scripts/run-in-hermes-env python hermes status';

  bool? _configFound;
  int _savedValues = 0;
  bool _checking = false;

  bool _running = false;
  bool _cancelRequested = false;
  SetupRunStatus _status = SetupRunStatus.idle;
  final List<SetupLogLine> _logs = [];
  StreamSubscription<String>? _sub;
  Timer? _notifyTimer;
  bool _disposed = false;

  bool? get configFound => _configFound;
  int get savedValues => _savedValues;
  bool get checking => _checking;
  bool get running => _running;
  SetupRunStatus get status => _status;
  List<SetupLogLine> get logs => List.unmodifiable(_logs);
  int get logCount => _logs.length;
  bool get hasTerminal => _logs.isNotEmpty || _running;
  String get logText => _logs.map((l) => l.toString()).join('\n');

  /// Counts `KEY=value` entries with a non-empty value in an .env file.
  /// Values are never kept or shown, only counted.
  static int countEnvValues(List<String> lines) {
    var count = 0;
    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final eq = line.indexOf('=');
      if (eq <= 0) continue;
      final key = line.substring(0, eq).trim();
      if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(key)) continue;
      var value = line.substring(eq + 1).trim();
      if (value.length >= 2 &&
          (value.startsWith('"') && value.endsWith('"') ||
              value.startsWith("'") && value.endsWith("'"))) {
        value = value.substring(1, value.length - 1).trim();
      }
      if (value.isNotEmpty) count++;
    }
    return count;
  }

  /// Reads the Hermes home inside the rootfs to see whether setup was done.
  Future<void> refresh() async {
    if (_checking || _disposed) return;
    _checking = true;
    _notify();
    try {
      final filesDir = await NativeBridge.getFilesDir();
      final home = '$filesDir/rootfs/ubuntu/root/.hermes';
      _configFound = File('$home/config.yaml').existsSync();
      final env = File('$home/.env');
      _savedValues =
          env.existsSync() ? countEnvValues(await env.readAsLines()) : 0;
    } catch (_) {
      _configFound = null;
      _savedValues = 0;
    } finally {
      _checking = false;
      _notify();
    }
  }

  /// Runs `hermes status` and streams its output.
  Future<void> runStatus() async {
    if (_running) return;
    _running = true;
    _cancelRequested = false;
    _status = SetupRunStatus.running;
    _logs.clear();
    _notify();

    await _sub?.cancel();
    _sub = NativeBridge.setupLogStream.listen(_onNative, onError: (_) {});
    addLog(SetupLogKind.command, r'$ hermes status');
    try {
      await NativeBridge.runInProot(statusCommand, timeout: 120, stream: true);
      _status = SetupRunStatus.completed;
      addLog(SetupLogKind.success, 'Done.');
    } catch (e) {
      if (_cancelRequested) {
        _status = SetupRunStatus.cancelled;
        addLog(SetupLogKind.error, 'Cancelled.');
      } else {
        _status = SetupRunStatus.failed;
        final detail = e is PlatformException ? (e.message ?? e.code) : '$e';
        addLog(SetupLogKind.error, 'Failed: $detail');
      }
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await _sub?.cancel();
      _sub = null;
      _notifyTimer?.cancel();
      _notifyTimer = null;
      _running = false;
      _notify();
    }
  }

  Future<void> cancel() async {
    if (!_running) return;
    _cancelRequested = true;
    try {
      await NativeBridge.cancelSetup();
    } catch (_) {}
  }

  void dismiss() {
    if (_running) return;
    _logs.clear();
    _status = SetupRunStatus.idle;
    _notify();
  }

  void addLog(SetupLogKind kind, String text) {
    final clean = text
        .replaceAll(AppConstants.ansiEscape, '')
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
        .trimRight();
    if (clean.isEmpty) return;
    _logs.add(SetupLogLine(DateTime.now(), kind, clean));
    if (_logs.length > maxLogLines) {
      _logs.removeRange(0, _logs.length - maxLogLines);
    }
    _scheduleNotify();
  }

  void _onNative(String event) {
    if (event.length < 2 || event[1] != '|') {
      addLog(SetupLogKind.stdout, event);
      return;
    }
    final isErr = event.startsWith('E|');
    addLog(isErr ? SetupLogKind.stderr : SetupLogKind.stdout, event.substring(2));
  }

  void _scheduleNotify() {
    if (_notifyTimer != null || _disposed) return;
    _notifyTimer = Timer(const Duration(milliseconds: 150), () {
      _notifyTimer = null;
      _notify();
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _notifyTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
