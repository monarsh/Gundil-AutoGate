import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'settings.dart';
import 'settings_page.dart';
import 'tuya.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late final Player _player = Player();
  late final VideoController _video = VideoController(_player);
  final List<StreamSubscription> _subs = [];
  Timer? _retry;
  TuyaClient? _tuya;

  bool _fullscreen = false;
  bool _videoReady = false;
  String? _videoStatus;
  String _gateStatus = '';
  GateAction? _busy;

  AppSettings get s => widget.settings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subs.add(_player.stream.width.listen((w) {
      if ((w ?? 0) > 0 && !_videoReady) setState(() => _videoReady = true);
    }));
    _subs.add(_player.stream.error.listen((e) => _scheduleRetry('Camera error: $e')));
    _subs.add(_player.stream.completed.listen((done) {
      if (done) _scheduleRetry('Stream ended. Retrying…');
    }));
    _applySettings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _retry?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Stop the stream in the background. Start it again when the app returns.
    if (state == AppLifecycleState.paused) {
      _retry?.cancel();
      _player.stop();
    } else if (state == AppLifecycleState.resumed) {
      _startVideo();
    }
  }

  void _applySettings() {
    _tuya = s.tuyaClient();
    _startVideo();
    _refreshDevice();
  }

  // ---------- Camera ----------

  Future<void> _startVideo() async {
    _retry?.cancel();
    final url = s.rtspUrl;
    if (url.isEmpty) {
      await _player.stop();
      setState(() {
        _videoReady = false;
        _videoStatus = 'No RTSP URL. Open Settings.';
      });
      return;
    }
    setState(() {
      _videoReady = false;
      _videoStatus = 'Connecting to camera…';
    });
    final native = _player.platform;
    if (native is NativePlayer) {
      await native.setProperty('rtsp-transport', s.forceTcp ? 'tcp' : 'udp');
      await native.setProperty('network-timeout', '8');
      await native.setProperty('cache', 'no'); // Low latency for live view.
    }
    await _player.setVolume(0);
    await _player.open(Media(url));
  }

  void _scheduleRetry(String msg) {
    if (!mounted) return;
    setState(() {
      _videoReady = false;
      _videoStatus = msg;
    });
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 3), _startVideo);
  }

  Future<void> _snapshot() async {
    if (!_videoReady) return _toast('Snapshot failed. Wait for the video.');
    try {
      final bytes = await _player.screenshot();
      if (bytes == null) return _toast('Snapshot failed.');
      if (!await Gal.hasPermission(toAlbum: true)) await Gal.requestPermission(toAlbum: true);
      await Gal.putImageBytes(bytes, album: 'AutoGate');
      _toast('Snapshot saved to the AutoGate album.');
    } catch (e) {
      _toast('Snapshot failed: $e');
    }
  }

  void _setFullscreen(bool on) {
    setState(() => _fullscreen = on);
    if (on) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setPreferredOrientations(
          [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations([]);
    }
  }

  // ---------- Gate (Tuya / Smart Life) ----------

  Future<void> _onGatePressed(GateAction a) async {
    HapticFeedback.mediumImpact();
    if (a == GateAction.open && s.confirmOpen) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: const Text('Open the gate now?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await _press(a);
  }

  Future<void> _press(GateAction a) async {
    final client = _tuya;
    if (client == null) return _toast('Smart Life is not set. Open Settings.');
    final cfg = s.button(a);
    setState(() {
      _busy = a;
      _gateStatus = 'Sending: ${a.label}…';
    });
    try {
      final value = TuyaClient.parseValue(cfg.value);
      await client.sendCommand(s.deviceId, cfg.code, value);
      // Pulse: release a boolean relay after the set time.
      if (value == true && cfg.pulseMs > 0) {
        await Future.delayed(Duration(milliseconds: cfg.pulseMs));
        await client.sendCommand(s.deviceId, cfg.code, false);
      }
      _setGateStatus('Command sent: ${a.label}');
    } catch (e) {
      _setGateStatus('Failed: $e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _refreshDevice() async {
    final client = _tuya;
    if (client == null) return _setGateStatus('Smart Life is not set. Open Settings.');
    _setGateStatus('Checking device…');
    try {
      final info = await client.info(s.deviceId);
      final name = info['name'] ?? s.deviceId;
      _setGateStatus(info['online'] == true ? '$name: online' : '$name: offline');
    } catch (e) {
      _setGateStatus('Failed: $e');
    }
  }

  void _setGateStatus(String t) {
    if (mounted) setState(() => _gateStatus = t);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openSettings() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => SettingsPage(settings: s)));
    _applySettings();
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final video = _buildVideo();
    if (_fullscreen) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) => _setFullscreen(false),
        child: Scaffold(
          backgroundColor: Colors.black,
          body: GestureDetector(onDoubleTap: () => _setFullscreen(false), child: video),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gundil AutoGate'),
        actions: [
          IconButton(
              tooltip: 'Settings', icon: const Icon(Icons.settings), onPressed: _openSettings),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            AspectRatio(aspectRatio: 16 / 9, child: video),
            _buildVideoToolbar(),
            Expanded(child: _buildControls()),
          ],
        ),
      ),
    );
  }

  Widget _buildVideo() {
    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Video(controller: _video, controls: NoVideoControls, fit: BoxFit.contain),
          if (!_videoReady && _videoStatus != null)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (s.rtspUrl.isNotEmpty) const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Container(
                    color: Colors.black54,
                    padding: const EdgeInsets.all(6),
                    child: Text(_videoStatus!, textAlign: TextAlign.center),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVideoToolbar() {
    return Container(
      color: const Color(0xFF1E2228),
      child: Row(
        children: [
          Expanded(
              child: IconButton(
                  tooltip: 'Snapshot',
                  icon: const Icon(Icons.photo_camera),
                  onPressed: _snapshot)),
          Expanded(
              child: IconButton(
                  tooltip: 'Reconnect', icon: const Icon(Icons.refresh), onPressed: _startVideo)),
          Expanded(
              child: IconButton(
                  tooltip: 'Fullscreen',
                  icon: const Icon(Icons.fullscreen),
                  onPressed: () => _setFullscreen(true))),
        ],
      ),
    );
  }

  Widget _buildControls() {
    const colors = {
      GateAction.open: Color(0xFF30A46C),
      GateAction.close: Color(0xFF2F7DF6),
      GateAction.lock: Color(0xFFF5A524),
      GateAction.stop: Color(0xFFE5484D),
    };
    const icons = {
      GateAction.open: Icons.keyboard_arrow_up,
      GateAction.close: Icons.keyboard_arrow_down,
      GateAction.lock: Icons.lock,
      GateAction.stop: Icons.pause,
    };
    final visible = GateAction.values.where((a) => s.button(a).code.isNotEmpty).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
                child: Text(_gateStatus, style: TextStyle(color: Colors.grey.shade400))),
            IconButton(
                tooltip: 'Check device',
                icon: const Icon(Icons.sync),
                onPressed: _refreshDevice),
          ],
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.8,
          children: [
            for (final a in visible)
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: colors[a],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _busy == null ? () => _onGatePressed(a) : null,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _busy == a
                        ? const SizedBox(
                            width: 36,
                            height: 36,
                            child: CircularProgressIndicator(color: Colors.white))
                        : Icon(icons[a], size: 40),
                    const SizedBox(height: 4),
                    Text(a.label, style: const TextStyle(fontSize: 16)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
