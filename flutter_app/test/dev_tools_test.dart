import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_agent_mobile/models/setup_log.dart';
import 'package:hermes_agent_mobile/services/dev_tools_controller.dart';

void main() {
  group('DevToolsController', () {
    test('parseStatus reads package=1/0 lines', () {
      const out = 'nodejs=1\nopenjdk-17-jdk-headless=0\n\nbuild-essential=1\nnoise\n';
      final parsed = DevToolsController.parseStatus(out);
      expect(parsed['nodejs'], true);
      expect(parsed['openjdk-17-jdk-headless'], false);
      expect(parsed['build-essential'], true);
      expect(parsed.containsKey('noise'), false);
    });

    test('parsePythonVersion reads the pyver line', () {
      expect(
        DevToolsController.parsePythonVersion('nodejs=1\npyver=Python 3.12.3\n'),
        'Python 3.12.3',
      );
      expect(
        DevToolsController.parsePythonVersion('pyver=bash: python3: not found'),
        isNull,
      );
    });

    test('check command covers every toolchain package', () {
      final cmd = DevToolsController.checkCommand();
      for (final spec in DevToolSpec.all) {
        expect(cmd, contains(spec.checkPackage));
      }
    });

    test('install and remove commands list the packages', () {
      final spec = DevToolSpec.all.firstWhere((s) => s.id == 'php');
      expect(DevToolsController.installCommand(spec),
          contains('apt-get install -y --no-install-recommends php-cli'));
      expect(DevToolsController.removeCommand(spec),
          contains('apt-get remove -y php-cli'));
    });

    test('log buffer strips ANSI and merges progress lines', () {
      final c = DevToolsController();
      c.addLog(SetupLogKind.stdout, '\x1b[32mReading done\x1b[0m');
      c.addLog(SetupLogKind.stdout, 'Unpacking foo (1/9) ...');
      c.addLog(SetupLogKind.stdout, 'Unpacking foo (2/9) ...');
      expect(c.logs.length, 2);
      expect(c.logs.first.text, 'Reading done');
      expect(c.logs.last.text, contains('(2/9)'));
      c.dispose();
    });
  });
}
