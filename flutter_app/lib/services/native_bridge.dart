import 'package:flutter/services.dart';
import '../constants.dart';

class NativeBridge {
  static const _channel = MethodChannel(AppConstants.channelName);
  static const _eventChannel = EventChannel(AppConstants.eventChannelName);

  static Future<String> getProotPath() async {
    return await _channel.invokeMethod('getProotPath');
  }

  static Future<String> getArch() async {
    return await _channel.invokeMethod('getArch');
  }

  static Future<String> getFilesDir() async {
    return await _channel.invokeMethod('getFilesDir');
  }

  static Future<String> getNativeLibDir() async {
    return await _channel.invokeMethod('getNativeLibDir');
  }

  static Future<bool> isBootstrapComplete() async {
    return await _channel.invokeMethod('isBootstrapComplete');
  }

  static Future<Map<String, dynamic>> getBootstrapStatus() async {
    final result = await _channel.invokeMethod('getBootstrapStatus');
    return Map<String, dynamic>.from(result);
  }

  static Future<bool> extractRootfs(String tarPath) async {
    return await _channel.invokeMethod('extractRootfs', {'tarPath': tarPath});
  }

  /// Runs [command] inside PRoot. With [stream] = true every stdout/stderr
  /// line is also pushed live through [setupLogStream] while it runs.
  static Future<String> runInProot(
    String command, {
    int timeout = 900,
    bool stream = false,
  }) async {
    return await _channel.invokeMethod('runInProot', {
      'command': command,
      'timeout': timeout,
      'stream': stream,
    });
  }

  /// Kills the running setup command (and flags the rootfs extraction to stop).
  static Future<bool> cancelSetup() async {
    return await _channel.invokeMethod('cancelSetup');
  }

  /// Starts `hermes dashboard` (port [port]); [lan] binds 0.0.0.0.
  static Future<bool> startDashboard({required bool lan, int port = 9119}) async {
    return await _channel
        .invokeMethod('startDashboard', {'lan': lan, 'port': port});
  }

  static Future<bool> stopDashboard() async {
    return await _channel.invokeMethod('stopDashboard');
  }

  /// Whether another app (by package id) is installed on this phone.
  static Future<bool> isAppInstalled(String package) async {
    return await _channel.invokeMethod('isAppInstalled', {'package': package});
  }

  /// Opens another installed app. Returns false when it is not installed.
  static Future<bool> launchApp(String package) async {
    return await _channel.invokeMethod('launchApp', {'package': package});
  }

  static Future<bool> isDashboardRunning() async {
    return await _channel.invokeMethod('isDashboardRunning');
  }

  /// Dashboard output: `O|line`, `E|line` and finally `X|exit <code>`.
  static Stream<String> get dashboardLogStream =>
      const EventChannel(AppConstants.dashboardLogEventChannelName)
          .receiveBroadcastStream()
          .where((e) => e is String)
          .cast<String>();

  /// Live setup output. Each event is `O|<line>` (stdout) or `E|<line>` (stderr).
  static Stream<String> get setupLogStream =>
      const EventChannel(AppConstants.setupLogEventChannelName)
          .receiveBroadcastStream()
          .where((e) => e is String)
          .cast<String>();

  static Future<bool> startGateway() async {
    return await _channel.invokeMethod('startGateway');
  }

  static Future<bool> stopGateway() async {
    return await _channel.invokeMethod('stopGateway');
  }

  static Future<bool> restartGateway() async {
    return await _channel.invokeMethod('restartGateway');
  }

  static Future<bool> isGatewayRunning() async {
    return await _channel.invokeMethod('isGatewayRunning');
  }

  static Future<bool> setupDirs() async {
    return await _channel.invokeMethod('setupDirs');
  }

  static Future<bool> prepareProotEnvironment() async {
    final result = await _channel.invokeMethod<bool>(
      'prepareProotEnvironment',
    );
    if (result != true) {
      throw Exception('Failed to prepare PRoot environment');
    }
    return true;
  }

  /// Authoritative DNS setup. Throws on failure (no silent fallback).
  static Future<bool> ensureDnsConfig() async {
    return await _channel.invokeMethod('ensureDnsConfig');
  }

  /// Backward-compatible alias used by existing screens; now routes through
  /// the authoritative writer as well.
  static Future<bool> writeResolv() async {
    return await ensureDnsConfig();
  }

  static Future<bool> registerMissingAndroidGroups() async {
    return await _channel.invokeMethod('registerMissingAndroidGroups');
  }

  static Future<String> readRootfsFile(String path) async {
    return await _channel.invokeMethod('readRootfsFile', {'path': path});
  }

  static Future<bool> writeRootfsFile(String path, String content) async {
    return await _channel
        .invokeMethod('writeRootfsFile', {'path': path, 'content': content});
  }

  static Future<bool> hasStoragePermission() async {
    return await _channel.invokeMethod('hasStoragePermission');
  }

  static Future<bool> requestStoragePermission() async {
    return await _channel.invokeMethod('requestStoragePermission');
  }

  /// Opens the Android Share Sheet (ACTION_SEND chooser).
  static Future<bool> shareText(String text) async {
    return await _channel.invokeMethod('shareText', {'text': text});
  }

  static Future<String> getExternalStoragePath() async {
    return await _channel.invokeMethod('getExternalStoragePath');
  }

  static Future<bool> isBatteryOptimized() async {
    return await _channel.invokeMethod('isBatteryOptimized');
  }

  static Future<bool> requestBatteryOptimization() async {
    return await _channel.invokeMethod('requestBatteryOptimization');
  }

  static Future<bool> startTerminalService() async {
    return await _channel.invokeMethod('startTerminalService');
  }

  static Future<bool> stopTerminalService() async {
    return await _channel.invokeMethod('stopTerminalService');
  }

  /// Native asks Dart to shut down every terminal session.
  static Stream<dynamic> get terminalControlStream =>
      const EventChannel(AppConstants.terminalControlEventChannelName)
          .receiveBroadcastStream();

  /// Reply to native after all sessions have been shut down. `verified` means
  /// PTY processes exited; it does NOT claim PRoot child processes are gone.
  static Future<bool> notifyTerminalShutdownComplete(bool verified) async {
    return await _channel.invokeMethod('terminalShutdownComplete', {
      'verified': verified,
    });
  }

  /// Register the PTY root PID so native can fingerprint and track its tree.
  static Future<bool> registerTerminalRoot(int sessionId, int pid) async {
    return await _channel.invokeMethod('registerTerminalRoot', {
      'sessionId': sessionId,
      'pid': pid,
    });
  }

  static Future<bool> unregisterTerminalRoot(int sessionId) async {
    return await _channel.invokeMethod('unregisterTerminalRoot', {
      'sessionId': sessionId,
    });
  }

  /// Confirm the PTY PID still exists and is a proot process before registration.
  static Future<bool> probeTerminalPid(
    int pid, {
    int timeoutMs = 1500,
  }) async {
    return await _channel.invokeMethod('probeTerminalPid', {
      'pid': pid,
      'timeoutMs': timeoutMs,
    });
  }

  /// Native verifies and terminates the whole PRoot/Bash/Python tree.
  static Future<bool> terminateTerminalTree(int sessionId) async {
    return await _channel.invokeMethod('terminateTerminalTree', {
      'sessionId': sessionId,
    });
  }

  static Future<bool> startSetupService() async {
    return await _channel.invokeMethod('startSetupService');
  }

  static Future<bool> stopSetupService() async {
    return await _channel.invokeMethod('stopSetupService');
  }

  static void updateSetupNotification(String text, {int progress = -1}) {
    _channel.invokeMethod('updateSetupNotification', {
      'text': text,
      'progress': progress,
    });
  }

  // Not an async* generator on purpose: cancelling a subscription to an
  // async* stream that is waiting for its next event does not complete until
  // that event arrives, which made `await subscription.cancel()` hang while
  // the gateway was quiet.
  static Stream<String> get gatewayLogStream => _eventChannel
      .receiveBroadcastStream()
      .where((event) => event is String)
      .cast<String>();
}
