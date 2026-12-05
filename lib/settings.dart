import 'package:shared_preferences/shared_preferences.dart';

import 'tuya.dart';

/// Gate buttons, as on the gate remote. The order is the order on the home screen.
/// Button A: double gate. Button B: single gate.
enum GateAction { doubleGate, singleGate }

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

/// One gate button: a Tuya data point (DP) code, the value to send, and an optional pulse.
class GateButtonConfig {
  GateButtonConfig({required this.code, required this.value, required this.pulseMs});

  String code;
  String value;
  int pulseMs;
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

  String get endpoint => _sp.getString('tuya_endpoint') ?? TuyaClient.regions.values.first;
  set endpoint(String v) => _sp.setString('tuya_endpoint', v);

  String get accessId => _sp.getString('tuya_access_id') ?? '';
  set accessId(String v) => _sp.setString('tuya_access_id', v.trim());

  String get accessSecret => _sp.getString('tuya_access_secret') ?? '';
  set accessSecret(String v) => _sp.setString('tuya_access_secret', v.trim());

  String get deviceId => _sp.getString('tuya_device_id') ?? '';
  set deviceId(String v) => _sp.setString('tuya_device_id', v.trim());

  bool get confirmOpen => _sp.getBool('confirm_open') ?? false;
  set confirmOpen(bool v) => _sp.setBool('confirm_open', v);

  bool get tuyaReady => accessId.isNotEmpty && accessSecret.isNotEmpty && deviceId.isNotEmpty;

  GateButtonConfig button(GateAction a) => GateButtonConfig(
        code: _sp.getString('btn_${a.key}_code') ?? a.defaultCode,
        value: _sp.getString('btn_${a.key}_value') ?? 'true',
        pulseMs: _sp.getInt('btn_${a.key}_pulse') ?? 1000,
      );

  Future<void> saveButton(GateAction a, GateButtonConfig c) async {
    await _sp.setString('btn_${a.key}_code', c.code.trim());
    await _sp.setString('btn_${a.key}_value', c.value.trim().isEmpty ? 'true' : c.value.trim());
    await _sp.setInt('btn_${a.key}_pulse', c.pulseMs);
  }

  TuyaClient? tuyaClient() =>
      tuyaReady ? TuyaClient(endpoint: endpoint, clientId: accessId, secret: accessSecret) : null;
}
