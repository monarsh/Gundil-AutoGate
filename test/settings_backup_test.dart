import 'package:autogate/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('export then import restores all settings', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await AppSettings.load();
    s.rtspUrl = 'rtsp://cam/1';
    s.forceTcp = false;
    s.accessId = 'id';
    s.accessSecret = 'secret';
    await s.saveButton(
      GateAction.doubleGate,
      GateButtonConfig(
        deviceId: 'dev1',
        deviceName: 'Gate',
        code: 'switch_2',
        switchName: 'Big',
        value: 'true',
        pulseMs: 700,
      ),
    );
    final json = s.exportJson();

    s.rtspUrl = 'changed';
    s.forceTcp = true;
    final n = await s.importJson(json);

    expect(n, greaterThan(5));
    expect(s.rtspUrl, 'rtsp://cam/1');
    expect(s.forceTcp, false);
    expect(s.accessSecret, 'secret');
    final b = s.button(GateAction.doubleGate);
    expect(
      [b.deviceId, b.deviceName, b.code, b.switchName, b.pulseMs],
      ['dev1', 'Gate', 'switch_2', 'Big', 700],
    );
  });

  test('import rejects other JSON', () async {
    SharedPreferences.setMockInitialValues({'rtsp_url': 'keep'});
    final s = await AppSettings.load();
    expect(() => s.importJson('{"a":1}'), throwsFormatException);
    expect(() => s.importJson('not json'), throwsFormatException);
    expect(s.rtspUrl, 'keep');
  });
}
