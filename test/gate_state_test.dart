import 'package:autogate/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gate state follows the status switch', () {
    expect(AppSettings.gateState(true, true), 'open');
    expect(AppSettings.gateState(false, true), 'closed');
    expect(AppSettings.gateState(true, false), 'closed');
    expect(AppSettings.gateState(false, false), 'open');
  });
}
