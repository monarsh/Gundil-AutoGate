import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'gate_icons.dart';
import 'power.dart';
import 'settings.dart';
import 'settings_page.dart';
import 'tuya.dart';
import 'updater.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.settings,
    this.demoVideo,
    this.demoStatus,
  });

  final AppSettings settings;

  /// Demo mode for README screenshots: show this widget instead of the camera.
  /// No player, no Tuya calls and no update checks.
  @visibleForTesting
  final Widget? demoVideo;

  /// Demo mode: the gate status text.
  @visibleForTesting
  final String? demoStatus;

  @override
  State<HomePage> createState() => _HomePageState();
}

// mpv reports some log messages as errors that do not stop the stream.
bool isFatalPlayerError(String e) {
  final t = e.toLowerCase();
  return !(t.contains('seek') || t.contains('force-seekable'));
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late final Player _player = Player();
  // Hardware decoding (MediaCodec) on: much less power than software decoding.
  // media_kit selects the best hwdec mode for the device.
  late final VideoController _video = VideoController(
    _player,
    configuration: const VideoControllerConfiguration(
      enableHardwareAcceleration: true,
    ),
  );
  final List<StreamSubscription> _subs = [];
  Timer? _retry;
  Timer? _updateTimer;
  TuyaClient? _tuya;
  final _power = PowerMonitor();
  int _retryCount = 0;

  bool _fullscreen = false;
  bool _videoReady = false;
  String? _videoStatus;
  String _gateStatus = '';
  GateAction? _busy;

  AppSettings get s => widget.settings;

  bool get _demo => widget.demoVideo != null;

  @override
  void initState() {
    super.initState();
    if (_demo) {
      _gateStatus = widget.demoStatus ?? '';
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    _subs.add(
      _player.stream.width.listen((w) {
        if ((w ?? 0) > 0 && !_videoReady) {
          _retryCount = 0;
          setState(() => _videoReady = true);
        }
      }),
    );
    _subs.add(_player.stream.error.listen(_onPlayerError));
    _subs.add(
      _player.stream.completed.listen((done) {
        if (done) _scheduleRetry('Stream ended.');
      }),
    );
    // Keep the screen on only with external power (charger, car head unit).
    // On battery the screen follows the Android screen timeout.
    _power.start(PowerMonitor.setWakelock);
    _applySettings();
    // Check GitHub for a new release after the first frame, then every hour.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Updater.check(context);
    });
    _updateTimer = Timer.periodic(Updater.interval, (_) {
      if (mounted) Updater.checkIfDue(context);
    });
  }

  @override
  void dispose() {
    if (_demo) return super.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _retry?.cancel();
    _updateTimer?.cancel();
    _power.dispose();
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
      PowerMonitor.setWakelock(false);
    } else if (state == AppLifecycleState.resumed) {
      _retryCount = 0;
      PowerMonitor.setWakelock(_power.external);
      _startVideo();
      // The timer does not run in the background. Check on return if an hour passed.
      Updater.checkIfDue(context);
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
    // Stop first: a property change on a loaded stream makes mpv seek,
    // and a live RTSP stream cannot seek.
    await _player.stop();
    final native = _player.platform;
    if (native is NativePlayer) {
      await native.setProperty('rtsp-transport', s.forceTcp ? 'tcp' : 'udp');
      await native.setProperty('network-timeout', '8');
      await native.setProperty('cache', 'no'); // Low latency for live view.
      // No audio decoding: the gate view is muted, so do not spend CPU on audio.
      await native.setProperty('aid', 'no');
    }
    await _player.setVolume(0);
    await _player.open(Media(url));
  }

  void _onPlayerError(String e) {
    // While frames arrive, the stream works. The "completed" event reports a real end.
    if (_videoReady || !isFatalPlayerError(e)) return;
    _scheduleRetry('Camera error: $e');
  }

  void _scheduleRetry(String msg) {
    if (!mounted) return;
    setState(() {
      _videoReady = false;
      _videoStatus = msg;
    });
    // Back off: 3, 6, 12 ... seconds, up to 60 s. Fewer reconnects use less power
    // when the camera is offline.
    final seconds = (3 << _retryCount.clamp(0, 5)).clamp(3, 60);
    _retryCount++;
    setState(() => _videoStatus = '$msg\nRetry in $seconds s.');
    _retry?.cancel();
    _retry = Timer(Duration(seconds: seconds), _startVideo);
  }

  Future<void> _snapshot() async {
    if (!_videoReady) return _toast('Snapshot failed. Wait for the video.');
    try {
      final bytes = await _player.screenshot();
      if (bytes == null) return _toast('Snapshot failed.');
      if (!await Gal.hasPermission(toAlbum: true))
        await Gal.requestPermission(toAlbum: true);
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
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations([]);
    }
  }

  // ---------- Gate (Tuya / Smart Life) ----------

  Future<void> _onGatePressed(GateAction a) async {
    HapticFeedback.mediumImpact();
    if (s.confirmOpen) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text('Press ${a.label} now?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('No'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Yes'),
            ),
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
    if (!cfg.ready) return _toast('${a.label} has no switch. Open Settings.');
    setState(() {
      _busy = a;
      _gateStatus = 'Sending: ${cfg.displayDevice} / ${cfg.displaySwitch}…';
    });
    try {
      final value = TuyaClient.parseValue(cfg.value);
      await client.sendCommand(cfg.deviceId, cfg.code, value);
      // Pulse: release a boolean relay after the set time.
      if (value == true && cfg.pulseMs > 0) {
        await Future.delayed(Duration(milliseconds: cfg.pulseMs));
        await client.sendCommand(cfg.deviceId, cfg.code, false);
      }
      _setGateStatus('Sent: ${cfg.displayDevice} / ${cfg.displaySwitch}');
    } catch (e) {
      _setGateStatus('Failed: $e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
    // Read the gate state again after the press.
    if (s.statusCode.isNotEmpty) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted && _busy == null) await _refreshDevice();
    }
  }

  Future<void> _refreshDevice() async {
    final client = _tuya;
    if (client == null)
      return _setGateStatus('Smart Life is not set. Open Settings.');
    // Check each device the gate buttons use, once.
    final devices = <String, String>{};
    for (final a in GateAction.values) {
      final c = s.button(a);
      if (c.ready) devices[c.deviceId] = c.displayDevice;
    }
    if (devices.isEmpty)
      return _setGateStatus('No switch selected. Open Settings.');
    _setGateStatus('Checking device…');
    final lines = <String>[];
    for (final e in devices.entries) {
      try {
        final info = await client.info(e.key);
        final name = e.value.isNotEmpty ? e.value : (info['name'] ?? e.key);
        lines.add(info['online'] == true ? '$name: online' : '$name: offline');
      } catch (err) {
        lines.add('${e.value}: $err');
      }
    }
    // Gate state from the status switch (for example "Mode gates Open/Close").
    if (s.statusCode.isNotEmpty && s.deviceId.isNotEmpty) {
      try {
        final on = (await client.switchStates(s.deviceId))[s.statusCode];
        if (on == null) {
          lines.add('Gate: unknown (${s.statusCode} not found)');
        } else {
          lines.add('Gate: ${AppSettings.gateState(on, s.statusOnIsOpen)}');
        }
      } catch (err) {
        lines.add('Gate: unknown ($err)');
      }
    }
    _setGateStatus(lines.join('\n'));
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
    // No video while Settings is open.
    _retry?.cancel();
    await _player.stop();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SettingsPage(settings: s)),
    );
    _retryCount = 0;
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
          body: GestureDetector(
            onDoubleTap: () => _setFullscreen(false),
            child: video,
          ),
        ),
      );
    }
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return Scaffold(
      appBar: AppBar(
        // Smaller bar in landscape: car screens are short (for example 1024 x 600).
        toolbarHeight: landscape ? 44 : null,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/logo.png',
                width: landscape ? 28 : 34,
                height: landscape ? 28 : 34,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Gundil AutoGate',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Check for update',
            icon: const Icon(Icons.system_update),
            onPressed: () => Updater.check(context, silent: false),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: SafeArea(
        child: landscape
            // Landscape: video on the left, gate buttons on the right.
            ? Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(child: video),
                        _buildVideoToolbar(),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: (MediaQuery.sizeOf(context).width * 0.3).clamp(
                      200.0,
                      360.0,
                    ),
                    child: _buildSideControls(),
                  ),
                ],
              )
            : Column(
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
          widget.demoVideo ??
              Video(
                controller: _video,
                controls: NoVideoControls,
                fit: BoxFit.contain,
              ),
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
              onPressed: _snapshot,
            ),
          ),
          Expanded(
            child: IconButton(
              tooltip: 'Reconnect',
              icon: const Icon(Icons.refresh),
              onPressed: _startVideo,
            ),
          ),
          Expanded(
            child: IconButton(
              tooltip: 'Fullscreen',
              icon: const Icon(Icons.fullscreen),
              onPressed: () => _setFullscreen(true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusRow({int? maxLines}) => Row(
    children: [
      Expanded(
        child: Text(
          _gateStatus,
          maxLines: maxLines,
          overflow: maxLines == null ? null : TextOverflow.ellipsis,
          style: TextStyle(color: Colors.grey.shade400),
        ),
      ),
      IconButton(
        tooltip: 'Check device',
        icon: const Icon(Icons.sync),
        onPressed: _refreshDevice,
      ),
    ],
  );

  List<GateAction> get _visibleButtons =>
      GateAction.values.where((a) => s.button(a).code.isNotEmpty).toList();

  Widget _gateButton(GateAction a, double iconWidth) {
    const buttonColor = Color(0xFF2F7DF6); // Blue for both gate buttons.
    final cfg = s.button(a);
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: buttonColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: _busy == null ? () => _onGatePressed(a) : null,
      // Symbol only, no text. The label is for screen readers.
      child: Semantics(
        label: '${a.label}: ${cfg.displaySwitch}',
        child: _busy == a
            ? const SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(color: Colors.white),
              )
            : GateIcon(isDouble: a == GateAction.doubleGate, width: iconWidth),
      ),
    );
  }

  /// Portrait: status, then the buttons side by side.
  Widget _buildControls() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _statusRow(),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.3,
          children: [for (final a in _visibleButtons) _gateButton(a, 130)],
        ),
      ],
    );
  }

  /// Landscape (car head unit): status, then the buttons stacked, filling the side panel.
  Widget _buildSideControls() {
    final buttons = _visibleButtons;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        children: [
          _statusRow(maxLines: 2),
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) => SizedBox(
                  width: double.infinity,
                  child: _gateButton(
                    buttons[i],
                    // Keep the symbol inside the button (symbol height = 0.6 x width).
                    [
                      c.maxWidth * 0.7,
                      (c.maxHeight - 16) / 0.6 * 0.8,
                      170.0,
                    ].reduce((x, y) => x < y ? x : y),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
