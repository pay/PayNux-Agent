import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import '../constants.dart';
import '../models/setup_log.dart';
import 'native_bridge.dart';

/// One optional toolchain that can be installed into / removed from the
/// Ubuntu rootfs with apt.
class DevToolSpec {
  final String id;
  final String title;
  final String shortName;
  final String subtitle;
  final List<String> packages;

  /// Package whose presence means "installed".
  final String checkPackage;

  /// False for tools the app itself relies on (no Remove button).
  final bool removable;

  const DevToolSpec({
    required this.id,
    required this.title,
    required this.shortName,
    required this.subtitle,
    required this.packages,
    required this.checkPackage,
    this.removable = true,
  });

  static const List<DevToolSpec> all = [
    DevToolSpec(
      id: 'python',
      title: 'Python',
      shortName: 'Python',
      subtitle: 'python3, pip and venv (apt)',
      packages: ['python3', 'python3-pip', 'python3-venv'],
      checkPackage: 'python3',
      removable: false,
    ),
    DevToolSpec(
      id: 'web',
      title: 'Web (JavaScript / TypeScript)',
      shortName: 'Node.js',
      subtitle: 'Node.js and npm',
      packages: ['nodejs', 'npm'],
      checkPackage: 'nodejs',
    ),
    DevToolSpec(
      id: 'java',
      title: 'Java (JDK 17)',
      shortName: 'Java',
      subtitle: 'OpenJDK 17 (headless)',
      packages: ['openjdk-17-jdk-headless'],
      checkPackage: 'openjdk-17-jdk-headless',
    ),
    DevToolSpec(
      id: 'cpp',
      title: 'C / C++',
      shortName: 'C/C++',
      subtitle: 'gcc, g++, make, cmake, gdb',
      packages: ['build-essential', 'cmake', 'gdb'],
      checkPackage: 'build-essential',
    ),
    DevToolSpec(
      id: 'php',
      title: 'PHP',
      shortName: 'PHP',
      subtitle: 'php-cli, common extensions and Composer',
      packages: [
        'php-cli',
        'php-mbstring',
        'php-xml',
        'php-curl',
        'php-zip',
        'unzip',
        'composer',
      ],
      checkPackage: 'php-cli',
    ),
  ];
}

/// Installs / removes toolchains and exposes the live output for the mini
/// terminal in Settings.
class DevToolsController extends ChangeNotifier {
  static const int maxLogLines = 2000;

  final Map<String, bool> _installed = {};
  bool _checking = false;
  bool _checkFailed = false;

  String? _pythonVersion;

  String? _busyId;
  String _busyAction = '';
  String _terminalTitle = '';
  SetupRunStatus _status = SetupRunStatus.idle;
  bool _cancelRequested = false;

  final List<SetupLogLine> _logs = [];
  String? _lastProgressKey;
  StreamSubscription<String>? _sub;
  final Stopwatch _watch = Stopwatch();
  Timer? _ticker;
  Timer? _notifyTimer;

  bool? installed(String id) => _installed[id];
  String? get pythonVersion => _pythonVersion;
  bool get checking => _checking;
  bool get checkFailed => _checkFailed;
  String? get busyId => _busyId;
  bool get isBusy => _busyId != null;
  String get busyAction => _busyAction;
  String get terminalTitle => _terminalTitle;
  SetupRunStatus get status => _status;
  List<SetupLogLine> get logs => List.unmodifiable(_logs);
  int get logCount => _logs.length;
  Duration get elapsed => _watch.elapsed;
  bool get hasTerminal => _logs.isNotEmpty || _status == SetupRunStatus.running;
  String get logText => _logs.map((l) => l.toString()).join('\n');

  // -- commands ---------------------------------------------------------------

  static String checkCommand() {
    final pkgs = DevToolSpec.all.map((s) => s.checkPackage).join(' ');
    return 'for p in $pkgs; do '
        'if dpkg -s "\$p" 2>/dev/null | grep -q "^Status: install ok installed"; '
        'then echo "\$p=1"; else echo "\$p=0"; fi; done; '
        'echo "pyver=\$(python3 --version 2>&1 | head -1)"';
  }

  static String installCommand(DevToolSpec spec) =>
      'export DEBIAN_FRONTEND=noninteractive; '
      'apt-get update -y && '
      'apt-get install -y --no-install-recommends ${spec.packages.join(' ')}';

  static String removeCommand(DevToolSpec spec) =>
      'export DEBIAN_FRONTEND=noninteractive; '
      'apt-get remove -y ${spec.packages.join(' ')}';

  /// Parses the output of [checkCommand] into `package -> installed`.
  static Map<String, bool> parseStatus(String output) {
    final result = <String, bool>{};
    for (final raw in output.split('\n')) {
      final line = raw.trim();
      final i = line.lastIndexOf('=');
      if (i <= 0) continue;
      final value = line.substring(i + 1);
      if (value != '0' && value != '1') continue;
      result[line.substring(0, i)] = value == '1';
    }
    return result;
  }

  /// Reads `pyver=Python 3.x.y` from the output of [checkCommand].
  static String? parsePythonVersion(String output) {
    for (final raw in output.split('\n')) {
      final line = raw.trim();
      if (line.startsWith('pyver=Python ')) {
        return line.substring('pyver='.length);
      }
    }
    return null;
  }

  // -- status -----------------------------------------------------------------

  Future<void> refresh() async {
    if (_checking || _busyId != null) return;
    _checking = true;
    notifyListeners();
    try {
      final out = await NativeBridge.runInProot(checkCommand(), timeout: 60);
      final pkgStatus = parseStatus(out);
      _pythonVersion = parsePythonVersion(out);
      for (final spec in DevToolSpec.all) {
        final v = pkgStatus[spec.checkPackage];
        if (v != null) _installed[spec.id] = v;
      }
      _checkFailed = pkgStatus.isEmpty;
    } catch (_) {
      _checkFailed = true;
    } finally {
      _checking = false;
      notifyListeners();
    }
  }

  // -- install / remove -------------------------------------------------------

  Future<void> run(DevToolSpec spec, {required bool install}) async {
    if (_busyId != null) return;
    _busyId = spec.id;
    _busyAction = install ? 'install' : 'remove';
    _terminalTitle = '${install ? 'Install' : 'Remove'} ${spec.shortName}';
    _cancelRequested = false;
    _status = SetupRunStatus.running;
    _logs.clear();
    _lastProgressKey = null;
    _watch
      ..reset()
      ..start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_busyId != null) notifyListeners();
    });
    notifyListeners();

    try {
      await NativeBridge.startSetupService();
    } catch (_) {}
    await _sub?.cancel();
    _sub = NativeBridge.setupLogStream.listen(_onNative, onError: (_) {});

    addLog(
      SetupLogKind.command,
      '\$ apt-get ${install ? 'install' : 'remove'} ${spec.packages.join(' ')}',
    );
    try {
      await NativeBridge.runInProot(
        install ? installCommand(spec) : removeCommand(spec),
        timeout: 1800,
        stream: true,
      );
      _status = SetupRunStatus.completed;
      addLog(
        SetupLogKind.success,
        install ? '${spec.shortName} installed.' : '${spec.shortName} removed.',
      );
    } catch (e) {
      if (_cancelRequested) {
        _status = SetupRunStatus.cancelled;
        addLog(SetupLogKind.error, 'Cancelled by user.');
      } else {
        _status = SetupRunStatus.failed;
        final detail = e is PlatformException ? (e.message ?? e.code) : '$e';
        addLog(SetupLogKind.error, 'Failed: $detail');
      }
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await _sub?.cancel();
      _sub = null;
      _watch.stop();
      _ticker?.cancel();
      _ticker = null;
      _notifyTimer?.cancel();
      _notifyTimer = null;
      try {
        await NativeBridge.stopSetupService();
      } catch (_) {}
      _busyId = null;
      notifyListeners();
      unawaited(refresh());
    }
  }

  Future<void> cancel() async {
    if (_busyId == null) return;
    _cancelRequested = true;
    addLog(SetupLogKind.info, 'Cancelling...');
    try {
      await NativeBridge.cancelSetup();
    } catch (_) {}
  }

  /// Hides the finished terminal.
  void dismiss() {
    if (_busyId != null) return;
    _logs.clear();
    _lastProgressKey = null;
    _status = SetupRunStatus.idle;
    notifyListeners();
  }

  // -- log buffer ---------------------------------------------------------------

  static final RegExp _progressLine = RegExp(
    r'^(Receiving objects|Resolving deltas|Unpacking |Selecting previously|Preparing to unpack|\(Reading database|Progress:)',
  );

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

  void _onNative(String event) {
    if (event.length < 2 || event[1] != '|') {
      addLog(SetupLogKind.stdout, event);
      return;
    }
    final isErr = event.startsWith('E|');
    addLog(isErr ? SetupLogKind.stderr : SetupLogKind.stdout, event.substring(2));
  }

  void _scheduleNotify() {
    if (_notifyTimer != null) return;
    _notifyTimer = Timer(const Duration(milliseconds: 100), () {
      _notifyTimer = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _notifyTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
