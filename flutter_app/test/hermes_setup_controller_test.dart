import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_agent_mobile/services/hermes_setup_controller.dart';

void main() {
  group('HermesSetupController.countEnvValues', () {
    test('counts only entries with a value', () {
      final n = HermesSetupController.countEnvValues([
        '# comment',
        '',
        'OPENROUTER_API_KEY=abc123',
        'TELEGRAM_BOT_TOKEN="tok"',
        'EMPTY_ONE=',
        'QUOTED_EMPTY=""',
        'not a pair',
        '1BAD=x',
      ]);
      expect(n, 2);
    });

    test('returns 0 for an empty file', () {
      expect(HermesSetupController.countEnvValues(const []), 0);
    });
  });
}
