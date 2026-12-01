import 'dart:async';

import 'package:flutter/foundation.dart';
import '../constants.dart';
import '../models/setup_log.dart';
import '../models/setup_state.dart';
import '../services/bootstrap_service.dart';
import '../services/native_bridge.dart';

class SetupProvider extends ChangeNotifier {
  static const int maxLogLines = 2000;

  final BootstrapService _bootstrapService = BootstrapService();
  SetupState _state = const SetupState();
  bool _isRunning = false;
  SetupRunStatus _status = SetupRunStatus.idle;

  final List<SetupLogLine> _logs = [];
  String? _lastProgressKey;

  StreamSubscription<String>? _logSub;
  final Stopwatch _watch = Stopwatch();
  Timer? _ticker;
  Timer? _notifyTimer;

  SetupState get state => _state;
  bool get isRunning => _isRunning;
  SetupRunStatus get status => _status;
  List<SetupLogLine> get logs => List.unmodifiable(_logs);
  int get logCount => _logs.length;
  Duration get elapsed => _watch.elapsed;

  /// Overall progress 0..1, or null when unknown (indeterminate).
  double? get overallProgress {
    if (_status == SetupRunStatus.completed) return 1.0;
    final o = _state.overall;
    return o;
  }

  Future<bool> checkIfSetupNeeded() async {
    _state = await _bootstrapService.checkStatus();
    notifyListeners();
    return !_state.isComplete;
  }

  // -- log handling ---------------------------------------------------------

  static final RegExp _progressLine = RegExp(
    r'^(Receiving objects|Resolving deltas|remote: |Unpacking |Selecting previously|Preparing to unpack|\(Reading database|Extracting templates|Progress:)',
  );

  /// Adds a line to the mini terminal. Progress-style lines (git/apt percent
  /// output, download progress) replace the previous progress line of the same
  /// kind instead of flooding the log.
  void addLog(SetupLogKind kind, String text, {bool progress = false}) {
    final clean = text
        .replaceAll(AppConstants.ansiEscape, '')
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
        .trimRight();
    if (clean.isEmpty) return;

    final isProgress = progress || _progressLine.hasMatch(clean);
    final key = clean.length > 14 ? clean.substring(0, 14) : clean;

    if (isProgress && _lastProgressKey == key && _logs.isNotEmpty) {
      _logs[_logs.length - 1] = SetupLogLine(DateTime.now(), kind, clean);
    } else {
      _logs.add(SetupLogLine(DateTime.now(), kind, clean));
      if (_logs.length > maxLogLines) {
        _logs.removeRange(0, _logs.length - maxLogLines);
      }
    }
    _lastProgressKey = isProgress ? key : null;
    _scheduleNotify();
  }

  void _onNativeLine(String event) {
    if (event.length < 2 || event[1] != '|') {
      addLog(SetupLogKind.stdout, event);
      return;
    }
    final isErr = event.startsWith('E|');
    addLog(isErr ? SetupLogKind.stderr : SetupLogKind.stdout, event.substring(2));
  }

  /// Coalesce bursts of output (apt/git can emit hundreds of lines per second)
  /// into ~10 UI updates per second.
  void _scheduleNotify() {
    if (_notifyTimer != null) return;
    _notifyTimer = Timer(const Duration(milliseconds: 100), () {
      _notifyTimer = null;
      notifyListeners();
    });
  }

  /// Whole log as plain text (for "copy log").
  String get logText => _logs.map((l) => l.toString()).join('\n');

  /// Last [n] output/error lines, used in the error card.
  List<SetupLogLine> lastLines([int n = 8]) {
    final relevant = _logs
        .where((l) =>
            l.kind == SetupLogKind.stdout ||
            l.kind == SetupLogKind.stderr ||
            l.kind == SetupLogKind.error)
        .toList();
    return relevant.length <= n
        ? relevant
        : relevant.sublist(relevant.length - n);
  }

  // -- run / cancel ---------------------------------------------------------

  Future<void> runSetup() async {
    if (_isRunning) return;
    _isRunning = true;
    _status = SetupRunStatus.running;
    _logs.clear();
    _lastProgressKey = null;
    _state = const SetupState(
      step: SetupStep.checkingStatus,
      message: 'Starting setup...',
    );
    _watch
      ..reset()
      ..start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isRunning) notifyListeners();
    });
    notifyListeners();

    await _logSub?.cancel();
    _logSub = NativeBridge.setupLogStream.listen(
      _onNativeLine,
      onError: (_) {},
    );

    try {
      await _bootstrapService.runFullSetup(
        onProgress: (state) {
          _state = state;
          _scheduleNotify();
        },
        onLog: addLog,
      );
    } finally {
      // Give native a moment to flush the last streamed lines.
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await _logSub?.cancel();
      _logSub = null;
      _watch.stop();
      _ticker?.cancel();
      _ticker = null;
      _notifyTimer?.cancel();
      _notifyTimer = null;

      _isRunning = false;
      if (_state.isComplete) {
        _status = SetupRunStatus.completed;
      } else if (_state.isCancelled) {
        _status = SetupRunStatus.cancelled;
      } else {
        _status = SetupRunStatus.failed;
      }
      notifyListeners();
    }
  }

  Future<void> cancel() async {
    if (!_isRunning) return;
    addLog(SetupLogKind.info, 'Cancelling setup...');
    await _bootstrapService.cancel();
  }

  void reset() {
    _state = const SetupState();
    _isRunning = false;
    _status = SetupRunStatus.idle;
    _logs.clear();
    _lastProgressKey = null;
    _watch
      ..stop()
      ..reset();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _notifyTimer?.cancel();
    _logSub?.cancel();
    super.dispose();
  }
}
