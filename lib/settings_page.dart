import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'gate_icons.dart';
import 'power.dart';
import 'settings.dart';
import 'tuya.dart';
import 'updater.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

/// Edit state of one gate button. The code field is the source of truth.
/// The switch name comes from the list that Tuya returns.
class _ButtonEdit {
  _ButtonEdit(this.saved)
    : code = TextEditingController(text: saved.code),
      value = TextEditingController(text: saved.value),
      pulse = TextEditingController(text: saved.pulseMs.toString());

  final GateButtonConfig saved;
  final TextEditingController code;
  final TextEditingController value;
  final TextEditingController pulse;
}

class _SettingsPageState extends State<SettingsPage> {
  AppSettings get s => widget.settings;

  late final _rtsp = TextEditingController(text: s.rtspUrl);
  late final _accessId = TextEditingController(text: s.accessId);
  late final _secret = TextEditingController(text: s.accessSecret);
  // Older versions stored the device per button. Use it if the shared ID is empty.
  late final _deviceId = TextEditingController(
    text: s.deviceId.isNotEmpty
        ? s.deviceId
        : s.button(GateAction.values.first).deviceId,
  );
  late String _deviceName = s.button(GateAction.values.first).deviceName;
  late bool _forceTcp = s.forceTcp;
  late bool _confirmOpen = s.confirmOpen;
  late bool _updatePre = s.updatePrerelease;
  late SaverMode _saverMode = s.saverMode;
  late ScreenMode _screenMode = s.screenMode;
  late final _idle = TextEditingController(text: s.idleMinutes.toString());
  late final _saverUrl = TextEditingController(text: s.saverRtspUrl);
  late String _endpoint = TuyaClient.regions.containsValue(s.endpoint)
      ? s.endpoint
      : TuyaClient.regions.values.first;
  late final Map<GateAction, _ButtonEdit> _buttons = {
    for (final a in GateAction.values) a: _ButtonEdit(s.button(a)),
  };

  /// Switches of the device, after "Load switches".
  List<TuyaSwitch>? _switches;
  bool _showSecret = false;
  bool _loading = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    if (s.tuyaReady && _deviceId.text.trim().isNotEmpty)
      _loadSwitches(save: false);
  }

  String _switchName(String code, GateButtonConfig saved) {
    for (final sw in _switches ?? <TuyaSwitch>[]) {
      if (sw.code == code) return sw.name;
    }
    return code == saved.code && _deviceId.text.trim() == saved.deviceId
        ? saved.switchName
        : '';
  }

  Future<void> _save() async {
    s.rtspUrl = _rtsp.text;
    s.forceTcp = _forceTcp;
    s.endpoint = _endpoint;
    s.accessId = _accessId.text;
    s.accessSecret = _secret.text;
    s.confirmOpen = _confirmOpen;
    s.updatePrerelease = _updatePre;
    s.saverMode = _saverMode;
    s.screenMode = _screenMode;
    s.idleMinutes = int.tryParse(_idle.text.trim()) ?? 2;
    s.saverRtspUrl = _saverUrl.text;
    final id = _deviceId.text.trim();
    if (id != s.deviceId) _deviceName = '';
    s.deviceId = id;
    // Both buttons use the one device.
    for (final e in _buttons.entries) {
      final b = e.value;
      final code = b.code.text.trim();
      await s.saveButton(
        e.key,
        GateButtonConfig(
          deviceId: id,
          deviceName: _deviceName,
          code: code,
          switchName: _switchName(code, b.saved),
          value: b.value.text,
          pulseMs: int.tryParse(b.pulse.text.trim()) ?? 0,
        ),
      );
    }
  }

  /// Reads the device name and its switches (with Smart Life names).
  Future<void> _loadSwitches({bool save = true}) async {
    if (save) await _save();
    final client = s.tuyaClient();
    final id = _deviceId.text.trim();
    if (client == null || id.isEmpty) {
      setState(
        () => _message = 'Fill in Access ID, Access Secret and Device ID.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _message = 'Loading switches…';
    });
    try {
      final info = await client.info(id);
      final switches = await client.listSwitches(id);
      _deviceName = (info['name'] ?? '').toString();
      _switches = switches;
      final online = info['online'] == true ? 'online' : 'offline';
      _message = switches.isEmpty
          ? '$_deviceName ($online): no on/off switches found.'
          : '$_deviceName ($online): ${switches.length} switches found.';
      await _save(); // Store the device and switch names.
    } catch (e) {
      _message = 'Failed: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  // ---------- Import and export ----------

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _exportFile() async {
    await _save();
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final name =
        'gundil-autogate-settings-${d.year}${two(d.month)}${two(d.day)}.json';
    try {
      final uri = await FilePicker.saveFile(
        fileName: name,
        bytes: Uint8List.fromList(utf8.encode(s.exportJson())),
        mimeType: 'application/json',
      );
      if (uri != null) _snack('Settings exported: $name');
    } catch (e) {
      _snack('Export failed: $e');
    }
  }

  Future<void> _importFile() async {
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty) return;
      final text = utf8.decode(await files.first.readAsBytes());
      await _import(text);
    } catch (e) {
      _snack('Import failed: $e');
    }
  }

  Future<void> _copy() async {
    await _save();
    await Clipboard.setData(ClipboardData(text: s.exportJson()));
    _snack('Settings copied. They include the Access Secret.');
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) return _snack('The clipboard is empty.');
    await _import(text);
  }

  /// Asks, replaces all settings, then closes Settings so the home screen reloads them.
  Future<void> _import(String text) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Import settings'),
        content: const Text(
          'Replace all current settings with the imported settings?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final n = await s.importJson(text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text('$n settings imported.')));
    } on FormatException catch (e) {
      _snack('Import failed: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    Widget header(String t) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(
        t,
        style: TextStyle(
          color: accent,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      // Keep the form readable on wide screens (car head units, tablets).
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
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
                decoration: const InputDecoration(
                  labelText: 'Access ID / Client ID',
                ),
              ),
              TextField(
                controller: _secret,
                obscureText: !_showSecret,
                decoration: InputDecoration(
                  labelText: 'Access Secret / Client Secret',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _showSecret ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () => setState(() => _showSecret = !_showSecret),
                  ),
                ),
              ),
              TextField(
                controller: _deviceId,
                decoration: const InputDecoration(
                  labelText: 'Device ID',
                  helperText: 'Tuya IoT Platform > Devices > Device ID',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loading ? null : _loadSwitches,
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_download),
                label: const Text('Load switches'),
              ),
              if (_message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SelectableText(
                    _message,
                    style: TextStyle(color: Colors.grey.shade400),
                  ),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ask before a gate button sends'),
                value: _confirmOpen,
                onChanged: (v) => setState(() => _confirmOpen = v),
              ),
              header('Gate buttons'),
              Text(
                'Tap "Load switches", then select the switch for each button. '
                'Select "None" to hide the button. '
                'Pulse (ms): send off after this time. 0 = no pulse.',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
              ),
              for (final e in _buttons.entries) _buttonCard(e.key, e.value),
              header('Power'),
              DropdownButtonFormField<SaverMode>(
                initialValue: _saverMode,
                decoration: const InputDecoration(labelText: 'Battery saver'),
                items: [
                  for (final m in SaverMode.values)
                    DropdownMenuItem(value: m, child: Text(m.label)),
                ],
                onChanged: (v) => setState(() => _saverMode = v ?? _saverMode),
              ),
              TextField(
                controller: _idle,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Battery saver: stop video after (minutes)',
                  helperText:
                      'No touch for this time stops the video. 0 = never.',
                ),
              ),
              TextField(
                controller: _saverUrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Battery saver: sub-stream RTSP URL (optional)',
                  helperText: 'Low resolution stream. Empty = main stream.',
                ),
              ),
              DropdownButtonFormField<ScreenMode>(
                initialValue: _screenMode,
                decoration: const InputDecoration(labelText: 'Keep screen on'),
                items: [
                  for (final m in ScreenMode.values)
                    DropdownMenuItem(value: m, child: Text(m.label)),
                ],
                onChanged: (v) =>
                    setState(() => _screenMode = v ?? _screenMode),
              ),
              const SizedBox(height: 4),
              Text(
                'Battery saver also stops hourly update checks. '
                'Auto = on when the device runs on battery or Android battery saver is on.',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
              ),
              header('Backup'),
              Text(
                'Export saves all settings, including the Access Secret. Keep the file private.',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _exportFile,
                    icon: const Icon(Icons.file_upload),
                    label: const Text('Export to file'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _importFile,
                    icon: const Icon(Icons.file_download),
                    label: const Text('Import from file'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _copy,
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _paste,
                    icon: const Icon(Icons.paste),
                    label: const Text('Paste'),
                  ),
                ],
              ),
              header('App update'),
              FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (_, snap) => Text(
                  snap.hasData
                      ? 'Version ${snap.data!.version} (build ${snap.data!.buildNumber})'
                      : '',
                  style: TextStyle(color: Colors.grey.shade400),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pre-release updates'),
                subtitle: const Text('Off = production versions only'),
                value: _updatePre,
                onChanged: (v) => setState(() => _updatePre = v),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await _save();
                  if (context.mounted) Updater.check(context, silent: false);
                },
                icon: const Icon(Icons.system_update),
                label: const Text('Check for update'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () async {
                  await _save();
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttonCard(GateAction a, _ButtonEdit b) {
    final code = b.code.text.trim();

    // Switch items: "None", the switches of the device, plus the saved switch.
    final swItems = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('None (hide button)')),
      for (final sw in _switches ?? <TuyaSwitch>[])
        DropdownMenuItem(
          value: sw.code,
          child: Text(
            sw.name == sw.code ? sw.code : '${sw.name}  (${sw.code})',
          ),
        ),
    ];
    if (code.isNotEmpty && !swItems.any((i) => i.value == code)) {
      final name = _switchName(code, b.saved);
      swItems.add(
        DropdownMenuItem(
          value: code,
          child: Text(name.isNotEmpty ? '$name  ($code)' : code),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GateIcon(isDouble: a == GateAction.doubleGate, width: 48),
                const SizedBox(width: 12),
                Text(
                  a.label,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            DropdownButtonFormField<String>(
              key: ValueKey('sw-${a.key}-$code-${swItems.length}'),
              initialValue: code,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Switch'),
              items: swItems,
              onChanged: (v) => setState(() => b.code.text = v ?? ''),
            ),
            TextField(
              controller: b.pulse,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Pulse (ms)'),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Advanced', style: TextStyle(fontSize: 14)),
              children: [
                TextField(
                  controller: b.code,
                  decoration: const InputDecoration(
                    labelText: 'DP code (for example switch_1)',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                TextField(
                  controller: b.value,
                  decoration: const InputDecoration(
                    labelText: 'Value (true, false, number or text)',
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
