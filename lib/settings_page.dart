import 'package:flutter/material.dart';

import 'settings.dart';
import 'tuya.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _ButtonFields {
  _ButtonFields(GateButtonConfig c)
      : code = TextEditingController(text: c.code),
        value = TextEditingController(text: c.value),
        pulse = TextEditingController(text: c.pulseMs.toString());

  final TextEditingController code;
  final TextEditingController value;
  final TextEditingController pulse;
}

class _SettingsPageState extends State<SettingsPage> {
  AppSettings get s => widget.settings;

  late final _rtsp = TextEditingController(text: s.rtspUrl);
  late final _accessId = TextEditingController(text: s.accessId);
  late final _secret = TextEditingController(text: s.accessSecret);
  late final _deviceId = TextEditingController(text: s.deviceId);
  late bool _forceTcp = s.forceTcp;
  late bool _confirmOpen = s.confirmOpen;
  late String _endpoint = TuyaClient.regions.containsValue(s.endpoint)
      ? s.endpoint
      : TuyaClient.regions.values.first;
  late final Map<GateAction, _ButtonFields> _buttons = {
    for (final a in GateAction.values) a: _ButtonFields(s.button(a)),
  };
  bool _showSecret = false;
  String _testResult = '';
  bool _testing = false;

  Future<void> _save() async {
    s.rtspUrl = _rtsp.text;
    s.forceTcp = _forceTcp;
    s.endpoint = _endpoint;
    s.accessId = _accessId.text;
    s.accessSecret = _secret.text;
    s.deviceId = _deviceId.text;
    s.confirmOpen = _confirmOpen;
    for (final e in _buttons.entries) {
      await s.saveButton(
        e.key,
        GateButtonConfig(
          code: e.value.code.text,
          value: e.value.value.text,
          pulseMs: int.tryParse(e.value.pulse.text.trim()) ?? 0,
        ),
      );
    }
  }

  /// Saves, then reads device info and status so the user can see valid DP codes.
  Future<void> _test() async {
    await _save();
    final client = s.tuyaClient();
    if (client == null) {
      setState(() => _testResult = 'Fill in Access ID, Access Secret and Device ID.');
      return;
    }
    setState(() {
      _testing = true;
      _testResult = 'Checking device…';
    });
    try {
      final info = await client.info(s.deviceId);
      final status = await client.status(s.deviceId);
      final sb = StringBuffer()
        ..writeln('Device: ${info['name']}')
        ..writeln('Online: ${info['online']}')
        ..writeln()
        ..writeln('Device DP codes:');
      for (final dp in status) {
        sb.writeln('• ${dp['code']} = ${dp['value']}');
      }
      _testResult = sb.toString();
    } catch (e) {
      _testResult = 'Failed: $e';
    }
    if (mounted) setState(() => _testing = false);
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    Widget header(String t) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(t, style: TextStyle(color: accent, fontSize: 16, fontWeight: FontWeight.bold)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          header('RTSP camera'),
          TextField(
            controller: _rtsp,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'RTSP URL',
              hintText: 'rtsp://user:pass@192.168.1.10:554/stream1',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Use TCP (more stable)'),
            value: _forceTcp,
            onChanged: (v) => setState(() => _forceTcp = v),
          ),
          header('Smart Life (Tuya Cloud)'),
          DropdownButtonFormField<String>(
            initialValue: _endpoint,
            decoration: const InputDecoration(labelText: 'Data center'),
            items: [
              for (final e in TuyaClient.regions.entries)
                DropdownMenuItem(value: e.value, child: Text(e.key)),
            ],
            onChanged: (v) => setState(() => _endpoint = v ?? _endpoint),
          ),
          TextField(
            controller: _accessId,
            decoration: const InputDecoration(labelText: 'Access ID / Client ID'),
          ),
          TextField(
            controller: _secret,
            obscureText: !_showSecret,
            decoration: InputDecoration(
              labelText: 'Access Secret / Client Secret',
              suffixIcon: IconButton(
                icon: Icon(_showSecret ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _showSecret = !_showSecret),
              ),
            ),
          ),
          TextField(
            controller: _deviceId,
            decoration: const InputDecoration(labelText: 'Device ID'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ask before a gate button sends'),
            value: _confirmOpen,
            onChanged: (v) => setState(() => _confirmOpen = v),
          ),
          header('Gate buttons'),
          Text(
            'DP code: for example switch_1. Leave the code empty to hide the button. '
            'Value: true, false, a number or text. '
            'Pulse (ms): send false after this time. 0 = no pulse.',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
          ),
          for (final e in _buttons.entries) ...[
            const SizedBox(height: 12),
            Text(e.key.label, style: const TextStyle(fontWeight: FontWeight.bold)),
            Row(
              children: [
                Expanded(
                    flex: 3,
                    child: TextField(
                        controller: e.value.code,
                        decoration: const InputDecoration(labelText: 'DP code'))),
                const SizedBox(width: 8),
                Expanded(
                    flex: 2,
                    child: TextField(
                        controller: e.value.value,
                        decoration: const InputDecoration(labelText: 'Value'))),
                const SizedBox(width: 8),
                Expanded(
                    flex: 2,
                    child: TextField(
                        controller: e.value.pulse,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Pulse (ms)'))),
              ],
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _testing ? null : _test,
                  child: const Text('Test connection'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    await _save();
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SelectableText(_testResult),
        ],
      ),
    );
  }
}
