import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_agent_mobile/services/dashboard_controller.dart';

void main() {
  group('DashboardController.hintFor', () {
    test('explains the LAN auth refusal', () {
      final hint = DashboardController.hintFor(
        'DashboardAuthRefusal: no auth provider configured',
      );
      expect(hint, contains('LAN access'));
    });

    test('explains a busy port', () {
      final hint = DashboardController.hintFor(
        'OSError: [Errno 98] Address already in use',
      );
      expect(hint, contains('already in use'));
    });

    test('ignores ordinary output', () {
      expect(DashboardController.hintFor('Hermes Web UI -> ready'), isNull);
    });
  });
}
