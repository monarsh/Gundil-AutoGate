import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Battery saver setting.
enum SaverMode {
  /// On when the device runs on battery, or Android battery saver is on.
  auto,
  on,
  off;

  String get label => switch (this) {
    SaverMode.auto => 'Auto (on battery)',
    SaverMode.on => 'Always on',
    SaverMode.off => 'Off',
  };
}

/// Keep-screen-on setting.
enum ScreenMode {
  /// Keep the screen on while the device has external power (car head unit, charger).
  charging,
  always,
  off;

  String get label => switch (this) {
    ScreenMode.charging => 'While charging',
    ScreenMode.always => 'Always',
    ScreenMode.off => 'Off',
  };
}

/// Power state of the device.
class PowerState {
  const PowerState({required this.external, required this.systemSaver});

  /// The device has external power: charging, full, or no battery (head unit).
  final bool external;

  /// Android battery saver (Power saving mode) is on.
  final bool systemSaver;

  static const unknown = PowerState(external: true, systemSaver: false);

  /// True if the app must save battery.
  bool saverActive(SaverMode mode) => switch (mode) {
    SaverMode.on => true,
    SaverMode.off => false,
    SaverMode.auto => !external || systemSaver,
  };

  /// True if the app keeps the screen on.
  bool keepScreenOn(ScreenMode mode) => switch (mode) {
    ScreenMode.always => true,
    ScreenMode.off => false,
    ScreenMode.charging => external,
  };

  /// "Unknown" counts as external power: car head units often have no battery.
  static bool isExternal(BatteryState s) => s != BatteryState.discharging;
}

/// Watches the battery and the Android battery saver.
class PowerMonitor {
  final _battery = Battery();
  final _changes = StreamController<PowerState>.broadcast();
  StreamSubscription<BatteryState>? _sub;
  PowerState state = PowerState.unknown;

  Stream<PowerState> get changes => _changes.stream;

  Future<void> start() async {
    _sub = _battery.onBatteryStateChanged.listen(
      (_) => refresh(),
      onError: (_) {},
    );
    await refresh();
  }

  /// Reads the battery state again (for example on return to the app).
  Future<void> refresh() async {
    var external = true;
    var saver = false;
    try {
      external = PowerState.isExternal(await _battery.batteryState);
    } catch (_) {}
    try {
      saver = await _battery.isInBatterySaveMode;
    } catch (_) {}
    final next = PowerState(external: external, systemSaver: saver);
    if (next.external != state.external ||
        next.systemSaver != state.systemSaver) {
      state = next;
      _changes.add(next);
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _changes.close();
    await setWakelock(false);
  }

  static Future<void> setWakelock(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {}
  }
}
