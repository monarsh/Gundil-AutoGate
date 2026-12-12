import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'power.dart';
import 'tuya.dart';

/// Gate buttons, as on the gate remote. The order is the order on the home screen.
/// Button B (single gate) is on the left. Button A (double gate) is on the right.
enum GateAction { singleGate, doubleGate }

extension GateActionLabel on GateAction {
  String get label => switch (this) {
    GateAction.doubleGate => 'Button A (double gate)',
    GateAction.singleGate => 'Button B (single gate)',
  };

  String get defaultCode => switch (this) {
    GateAction.doubleGate => 'switch_1',
    GateAction.singleGate => 'switch_2',
  };

  /// Storage key.
  String get key => switch (this) {
    GateAction.doubleGate => 'a',
    GateAction.singleGate => 'b',
  };
}

/// One gate button: a Tuya device, one switch (DP code) on it, the value to send,
/// and an optional pulse. Names are shown to the user. IDs and codes are sent to Tuya.
class GateButtonConfig {
  GateButtonConfig({
    required this.deviceId,
    required this.deviceName,
    required this.code,
    required this.switchName,
    required this.value,
    required this.pulseMs,
  });

  String deviceId;
  String deviceName;
  String code;
  String switchName;
  String value;
  int pulseMs;

  bool get ready => deviceId.isNotEmpty && code.isNotEmpty;

  String get displayDevice => deviceName.isNotEmpty ? deviceName : deviceId;
  String get displaySwitch => switchName.isNotEmpty ? switchName : code;
}

class AppSettings {
  AppSettings._(this._sp);

  final SharedPreferences _sp;

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  String get rtspUrl => _sp.getString('rtsp_url') ?? '';
  set rtspUrl(String v) => _sp.setString('rtsp_url', v.trim());

  bool get forceTcp => _sp.getBool('force_tcp') ?? true;
  set forceTcp(bool v) => _sp.setBool('force_tcp', v);

  String get endpoint =>
      _sp.getString('tuya_endpoint') ?? TuyaClient.regions.values.first;
  set endpoint(String v) => _sp.setString('tuya_endpoint', v);

  String get accessId => _sp.getString('tuya_access_id') ?? '';
  set accessId(String v) => _sp.setString('tuya_access_id', v.trim());

  String get accessSecret => _sp.getString('tuya_access_secret') ?? '';
  set accessSecret(String v) => _sp.setString('tuya_access_secret', v.trim());

  /// Tuya Device ID. Both gate buttons use this device.
  String get deviceId => _sp.getString('tuya_device_id') ?? '';
  set deviceId(String v) => _sp.setString('tuya_device_id', v.trim());

  /// Self-update also installs pre-releases. Key shared with [Updater.prereleaseKey].
  bool get updatePrerelease => _sp.getBool('update_prerelease') ?? true;
  set updatePrerelease(bool v) => _sp.setBool('update_prerelease', v);

  // ---------- Power ----------

  SaverMode get saverMode => SaverMode.values.firstWhere(
    (m) => m.name == _sp.getString('power_saver'),
    orElse: () => SaverMode.auto,
  );
  set saverMode(SaverMode v) => _sp.setString('power_saver', v.name);

  ScreenMode get screenMode => ScreenMode.values.firstWhere(
    (m) => m.name == _sp.getString('power_screen'),
    orElse: () => ScreenMode.charging,
  );
  set screenMode(ScreenMode v) => _sp.setString('power_screen', v.name);

  /// Battery saver: stop the video after this many minutes without a touch. 0 = never.
  int get idleMinutes => _sp.getInt('power_idle_minutes') ?? 2;
  set idleMinutes(int v) => _sp.setInt('power_idle_minutes', v < 0 ? 0 : v);

  /// Battery saver: low-resolution camera stream (sub-stream). Empty = main stream.
  String get saverRtspUrl => _sp.getString('power_rtsp_url') ?? '';
  set saverRtspUrl(String v) => _sp.setString('power_rtsp_url', v.trim());

  bool get confirmOpen => _sp.getBool('confirm_open') ?? false;
  set confirmOpen(bool v) => _sp.setBool('confirm_open', v);

  bool get tuyaReady => accessId.isNotEmpty && accessSecret.isNotEmpty;

  GateButtonConfig button(GateAction a) => GateButtonConfig(
    deviceId: _sp.getString('btn_${a.key}_device_id') ?? deviceId,
    deviceName: _sp.getString('btn_${a.key}_device_name') ?? '',
    code: _sp.getString('btn_${a.key}_code') ?? a.defaultCode,
    switchName: _sp.getString('btn_${a.key}_switch_name') ?? '',
    value: _sp.getString('btn_${a.key}_value') ?? 'true',
    pulseMs: _sp.getInt('btn_${a.key}_pulse') ?? 1000,
  );

  Future<void> saveButton(GateAction a, GateButtonConfig c) async {
    await _sp.setString('btn_${a.key}_device_id', c.deviceId.trim());
    await _sp.setString('btn_${a.key}_device_name', c.deviceName.trim());
    await _sp.setString('btn_${a.key}_code', c.code.trim());
    await _sp.setString('btn_${a.key}_switch_name', c.switchName.trim());
    await _sp.setString(
      'btn_${a.key}_value',
      c.value.trim().isEmpty ? 'true' : c.value.trim(),
    );
    await _sp.setInt('btn_${a.key}_pulse', c.pulseMs);
  }

  TuyaClient? tuyaClient() => tuyaReady
      ? TuyaClient(endpoint: endpoint, clientId: accessId, secret: accessSecret)
      : null;

  // ---------- Import and export ----------

  static const _exportApp = 'gundil-autogate';
  static const _exportVersion = 1;

  /// All settings as JSON text. Includes the Tuya Access Secret.
  String exportJson() {
    final data = <String, Object?>{
      for (final k in _sp.getKeys().toList()..sort()) k: _sp.get(k),
    };
    return const JsonEncoder.withIndent('  ').convert({
      'app': _exportApp,
      'format': _exportVersion,
      'exported': DateTime.now().toIso8601String(),
      'settings': data,
    });
  }

  /// Replaces all settings with the settings in [text]. Returns the number of settings.
  /// Throws [FormatException] if the text is not a Gundil AutoGate export.
  Future<int> importJson(String text) async {
    final Object? root;
    try {
      root = jsonDecode(text);
    } catch (_) {
      throw const FormatException('The file is not valid JSON.');
    }
    if (root is! Map || root['app'] != _exportApp || root['settings'] is! Map) {
      throw const FormatException(
        'The file is not a Gundil AutoGate settings export.',
      );
    }
    if ((root['format'] as num? ?? 0) > _exportVersion) {
      throw const FormatException(
        'The file is from a newer app version. Update the app first.',
      );
    }
    final settings = (root['settings'] as Map).cast<String, Object?>();
    await _sp.clear();
    for (final e in settings.entries) {
      final v = e.value;
      if (v is bool) {
        await _sp.setBool(e.key, v);
      } else if (v is int) {
        await _sp.setInt(e.key, v);
      } else if (v is double) {
        await _sp.setDouble(e.key, v);
      } else if (v is String) {
        await _sp.setString(e.key, v);
      } else if (v is List) {
        await _sp.setStringList(e.key, v.map((x) => x.toString()).toList());
      }
    }
    return settings.length;
  }
}
