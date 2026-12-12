import 'package:autogate/power.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unknown battery (head unit) counts as external power', () {
    expect(PowerMonitor.isExternal(BatteryState.unknown), isTrue);
    expect(PowerMonitor.isExternal(BatteryState.charging), isTrue);
    expect(PowerMonitor.isExternal(BatteryState.full), isTrue);
    expect(PowerMonitor.isExternal(BatteryState.connectedNotCharging), isTrue);
    expect(PowerMonitor.isExternal(BatteryState.discharging), isFalse);
  });
}
