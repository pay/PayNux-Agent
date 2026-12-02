import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import '../constants.dart';
import '../models/setup_log.dart';
import 'native_bridge.dart';
import 'preferences_service.dart';

enum DashboardStatus { stopped, starting, running, error }

/// Starts / stops `hermes dashboard` and tells whether it is on.
///
/// "On" means the dashboard port answers on 127.0.0.1, which is checked with a
/// plain socket probe: it does not depend on parsing Hermes output.
class DashboardController extends ChangeNotifier {
  static const int port = 9119;
  static const int maxLogLines = 500;

  final PreferencesService _prefs = PreferencesService();

  DashboardStatus _status = DashboardStatus.stopped;
  String? _error;
  bool _autoStart = false;
  bool _lan = false;
  bool _busy = false;
  bool _stopRequested = false;
  bool _disposed = false;
  DateTime? _startedAt;

  final List<SetupLogLine> _logs = [];
  StreamSubscription<String>? _sub;
  Timer? _poll;
  Timer? _notifyTimer;

  DashboardController() {
    unawaited(_init());
  }

  DashboardStatus get status => _status;
  String? get error => _error;
  bool get autoStart => _autoStart;
  bool get lan => _lan;
  bool get busy => _busy;
  bool get isOn => _status == DashboardStatus.running;
  bool get isStarting => _status == DashboardStatus.starting;
  String get url => 'http://127.0.0.1:$port';
  List<SetupLogLine> get logs => List.unmodifiable(_logs);
  int get logCount => _logs.length;
  String get logText => _logs.map((l) => l.toString()).join('\n');

  // -- lifecycle ----------------------------------------------------------------

  Future<void> _init() async {
    try {
      await _prefs.init();
      _autoStart = _prefs.autoStartDashboard;
      _lan = _prefs.dashboardLan;
    } catch (_) {}
    _sub = NativeBridge.dashboardLogStream.listen(_onNative, onError: (_) {});
    await refresh();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => refresh());

    if (_autoStart && _status == DashboardStatus.stopped && _prefs.setupComplete) {
      // Give the gateway a head start; the dashboard is independent of it.
      await Future<void>.delayed(const Duration(seconds: 4));
      if (!_disposed && _status == DashboardStatus.stopped) await start();
    }
    _notify();
  }

  /// Re-checks whether the dashboard is up and updates [status].
  Future<void> refresh() async {
    if (_disposed) return;
    final listening = await _probe();
    bool processAlive;
    try {
      processAlive = await NativeBridge.isDashboardRunning();
    } catch (_) {
      processAlive = false;
    }

    if (listening) {
      _error = null;
      _set(DashboardStatus.running);
    } else if (processAlive) {
      final started = _startedAt;
      if (started != null &&
          DateTime.now().difference(started) > const Duration(minutes: 3)) {
        _error = 'Dashboard did not open port $port. Check the log.';
        _set(DashboardStatus.error);
      } else {
        _set(DashboardStatus.starting);
      }
    } else if (_status == DashboardStatus.running) {
      // It was on and is gone now.
      _set(DashboardStatus.stopped);
    } else if (_status == DashboardStatus.starting && !_busy) {
      _error ??= 'Dashboard stopped before it was ready. Check the log.';
      _set(DashboardStatus.error);
    }
  }

  Future<bool> _probe() async {
    try {
      final socket = await Socket.connect(
        '127.0.0.1',
        port,
        timeout: const Duration(seconds: 1),
      );
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  // -- actions --------------------------------------------------------------------

  Future<void> start() async {
    if (_busy || _status == DashboardStatus.running) return;
    _busy = true;
    _stopRequested = false;
    _error = null;
    _logs.clear();
    _startedAt = DateTime.now();
    _set(DashboardStatus.starting);
    addLog(
      SetupLogKind.command,
      '\$ hermes dashboard --host ${_lan ? '0.0.0.0' : '127.0.0.1'} '
      '--port $port --no-open',
    );
    try {
      await NativeBridge.startDashboard(lan: _lan, port: port);
    } catch (e) {
      final detail = e is PlatformException ? (e.message ?? e.code) : '$e';
      _error = 'Could not start the dashboard: $detail';
      addLog(SetupLogKind.error, _error!);
      _set(DashboardStatus.error);
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> stop() async {
    if (_busy) return;
    _busy = true;
    _stopRequested = true;
    _error = null;
    addLog(SetupLogKind.info, 'Stopping dashboard...');
    _notify();
    try {
      await NativeBridge.stopDashboard();
      addLog(SetupLogKind.success, 'Dashboard stopped.');
    } catch (e) {
      final detail = e is PlatformException ? (e.message ?? e.code) : '$e';
      addLog(SetupLogKind.error, 'Stop failed: $detail');
    } finally {
      _busy = false;
      _set(DashboardStatus.stopped);
      unawaited(refresh());
    }
  }

  Future<void> toggle() => (isOn || isStarting) ? stop() : start();

  void setAutoStart(bool value) {
    _autoStart = value;
    try {
      _prefs.autoStartDashboard = value;
    } catch (_) {}
    _notify();
  }

  /// Applies on the next start.
  void setLan(bool value) {
    _lan = value;
    try {
      _prefs.dashboardLan = value;
    } catch (_) {}
    _notify();
  }

  void clearLog() {
    _logs.clear();
    _notify();
  }

  // -- log handling ---------------------------------------------------------------

  /// Plain-language hint for known Hermes refusals, or null.
  static String? hintFor(String line) {
    final l = line.toLowerCase();
    if (l.contains('auth provider') || l.contains('dashboardauthrefusal')) {
      return 'LAN access needs a dashboard login (auth provider). '
          'Turn off "Allow other devices", or configure a login in Hermes.';
    }
    if (l.contains('address already in use') || l.contains('errno 98')) {
      return 'Port $port is already in use. Stop the other dashboard first.';
    }
    return null;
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
    final hint = hintFor(clean);
    if (hint != null && kind != SetupLogKind.info) _error = hint;
    _scheduleNotify();
  }

  void _onNative(String event) {
    if (event.length < 2 || event[1] != '|') {
      addLog(SetupLogKind.stdout, event);
      return;
    }
    final body = event.substring(2);
    switch (event[0]) {
      case 'E':
        addLog(SetupLogKind.stderr, body);
      case 'X':
        addLog(SetupLogKind.info, body);
        if (!_stopRequested && _status != DashboardStatus.stopped) {
          _error ??= 'Dashboard exited unexpectedly ($body).';
          _set(DashboardStatus.error);
        }
      default:
        addLog(SetupLogKind.stdout, body);
    }
  }

  // -- notification ---------------------------------------------------------------

  void _set(DashboardStatus value) {
    if (_status != value) {
      _status = value;
      if (value == DashboardStatus.running) {
        addLog(SetupLogKind.success, 'Dashboard is on: $url');
      }
    }
    _notify();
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
    _poll?.cancel();
    _notifyTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
