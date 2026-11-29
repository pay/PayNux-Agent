import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_agent_mobile/models/setup_log.dart';
import 'package:hermes_agent_mobile/providers/setup_provider.dart';

void main() {
  group('SetupProvider live log', () {
    test('adds lines in order and strips ANSI codes', () {
      final p = SetupProvider();
      p.addLog(SetupLogKind.command, r'$ apt-get update');
      p.addLog(SetupLogKind.stdout, '\x1b[32mHit:1 http://example\x1b[0m');
      expect(p.logs.length, 2);
      expect(p.logs[1].text, 'Hit:1 http://example');
      p.dispose();
    });

    test('progress lines replace the previous progress line', () {
      final p = SetupProvider();
      p.addLog(SetupLogKind.stdout, 'Receiving objects:  10% (1/10)');
      p.addLog(SetupLogKind.stdout, 'Receiving objects:  50% (5/10)');
      p.addLog(SetupLogKind.stdout, 'Receiving objects: 100% (10/10)');
      expect(p.logs.length, 1);
      expect(p.logs.single.text, contains('100%'));
      p.addLog(SetupLogKind.stdout, 'done');
      expect(p.logs.length, 2);
      p.dispose();
    });

    test('log is capped at maxLogLines', () {
      final p = SetupProvider();
      for (var i = 0; i < SetupProvider.maxLogLines + 50; i++) {
        p.addLog(SetupLogKind.stdout, 'line $i');
      }
      expect(p.logCount, SetupProvider.maxLogLines);
      expect(p.logs.last.text, 'line ${SetupProvider.maxLogLines + 49}');
      p.dispose();
    });

    test('lastLines returns only output/error lines', () {
      final p = SetupProvider();
      p.addLog(SetupLogKind.info, 'info');
      p.addLog(SetupLogKind.stderr, 'boom');
      p.addLog(SetupLogKind.error, 'failed');
      expect(p.lastLines(5).map((l) => l.text), ['boom', 'failed']);
      p.dispose();
    });
  });
}
