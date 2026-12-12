import 'package:autogate/power.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const battery = PowerState(external: false, systemSaver: false);
  const charger = PowerState(external: true, systemSaver: false);
  const chargerSaver = PowerState(external: true, systemSaver: true);

  test('auto saver: on battery or Android saver', () {
    expect(battery.saverActive(SaverMode.auto), isTrue);
    expect(charger.saverActive(SaverMode.auto), isFalse);
    expect(chargerSaver.saverActive(SaverMode.auto), isTrue);
    expect(charger.saverActive(SaverMode.on), isTrue);
    expect(battery.saverActive(SaverMode.off), isFalse);
  });

  test('keep screen on while charging', () {
    expect(charger.keepScreenOn(ScreenMode.charging), isTrue);
    expect(battery.keepScreenOn(ScreenMode.charging), isFalse);
    expect(battery.keepScreenOn(ScreenMode.always), isTrue);
    expect(charger.keepScreenOn(ScreenMode.off), isFalse);
  });

  test('unknown battery (head unit) counts as external power', () {
    expect(PowerState.isExternal(BatteryState.unknown), isTrue);
    expect(PowerState.isExternal(BatteryState.discharging), isFalse);
    expect(PowerState.isExternal(BatteryState.charging), isTrue);
  });
}
