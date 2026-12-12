import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Watches the power source. The app keeps the screen on only with external power.
class PowerMonitor {
  final _battery = Battery();
  StreamSubscription<BatteryState>? _sub;
  bool _external = true;

  /// The device has external power: charging, full, or no battery (car head unit).
  bool get external => _external;

  /// "Unknown" counts as external power: car head units often have no battery.
  static bool isExternal(BatteryState s) => s != BatteryState.discharging;

  /// Starts to watch. [onChange] runs when the power source changes.
  Future<void> start(void Function(bool external) onChange) async {
    Future<void> read(BatteryState? s) async {
      try {
        s ??= await _battery.batteryState;
      } catch (_) {
        return;
      }
      final next = isExternal(s);
      if (next != _external) {
        _external = next;
        onChange(next);
      }
    }

    _sub = _battery.onBatteryStateChanged.listen(read, onError: (_) {});
    await read(null);
    onChange(_external);
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await setWakelock(false);
  }

  static Future<void> setWakelock(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {}
  }
}
