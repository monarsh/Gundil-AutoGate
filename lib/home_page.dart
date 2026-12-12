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

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late final Player _player = Player();
  late final VideoController _video = VideoController(_player);
  final List<StreamSubscription> _subs = [];
  Timer? _retry;
  Timer? _updateTimer;
  Timer? _idleTimer;
  TuyaClient? _tuya;
  PowerMonitor? _power;
  PowerState _ps = PowerState.unknown;
  int _retryCount = 0;

  /// Battery saver stopped the video after the idle time. A touch starts it again.
  bool _idlePaused = false;

  bool _fullscreen = false;
  bool _videoReady = false;
  String? _videoStatus;
  String _gateStatus = '';
  GateAction? _busy;

  AppSettings get s => widget.settings;

  bool get _demo => widget.demoVideo != null;

  bool get _saver => _ps.saverActive(s.saverMode);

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
    _subs.add(
      _player.stream.error.listen((e) => _scheduleRetry('Camera error: $e')),
    );
    _subs.add(
      _player.stream.completed.listen((done) {
        if (done) _scheduleRetry('Stream ended. Retrying…');
      }),
    );
    final power = PowerMonitor();
    _power = power;
    _subs.add(power.changes.listen(_onPower));
    power.start();
    _applySettings();
    _applyPower();
    // Check GitHub for a new release after the first frame, then every hour.
    // Battery saver: no hourly checks (start and manual checks only).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Updater.check(context);
    });
    _updateTimer = Timer.periodic(Updater.interval, (_) {
      if (mounted && !_saver) Updater.checkIfDue(context);
    });
  }

  @override
  void dispose() {
    if (_demo) return super.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _retry?.cancel();
    _updateTimer?.cancel();
    _idleTimer?.cancel();
    _power?.dispose();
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
      _idleTimer?.cancel();
      _player.stop();
      PowerMonitor.setWakelock(false);
    } else if (state == AppLifecycleState.resumed) {
      _idlePaused = false;
      _retryCount = 0;
      _power?.refresh();
      _startVideo();
      _applyPower();
      // The timer does not run in the background. Check on return if an hour passed.
      if (!_saver) Updater.checkIfDue(context);
    }
  }

  void _applySettings() {
    _tuya = s.tuyaClient();
    _startVideo();
    _refreshDevice();
  }

  // ---------- Power ----------

  void _onPower(PowerState ps) {
    final before = _saver;
    setState(() => _ps = ps);
    _applyPower();
    // The saver stream URL depends on the saver state.
    if (before != _saver && s.saverRtspUrl.isNotEmpty && !_idlePaused)
      _startVideo();
  }

  /// Applies the screen setting and the idle timer.
  void _applyPower() {
    PowerMonitor.setWakelock(_ps.keepScreenOn(s.screenMode));
    _resetIdle();
  }

  void _resetIdle() {
    _idleTimer?.cancel();
    if (_demo || _idlePaused || !_saver || s.idleMinutes <= 0) return;
    _idleTimer = Timer(Duration(minutes: s.idleMinutes), _idleStop);
  }

  void _idleStop() {
    if (!mounted) return;
    _retry?.cancel();
    _player.stop();
    setState(() {
      _idlePaused = true;
      _videoReady = false;
      _videoStatus = 'Video paused to save battery.\nTap to resume.';
    });
  }

  /// Any touch: start the video again if the saver paused it, and restart the idle timer.
  void _onUserTouch() {
    if (_idlePaused) {
      _idlePaused = false;
      _retryCount = 0;
      _startVideo();
    }
    _resetIdle();
  }

  // ---------- Camera ----------

  Future<void> _startVideo() async {
    _retry?.cancel();
    if (_idlePaused) return;
    // Battery saver: use the sub-stream if one is set.
    final url = _saver && s.saverRtspUrl.isNotEmpty
        ? s.saverRtspUrl
        : s.rtspUrl;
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
    // Back off: 3, 6, 12 ... seconds, up to 60 s (120 s with battery saver).
    final maxSeconds = _saver ? 120 : 60;
    final seconds = (3 << _retryCount.clamp(0, 6)).clamp(3, maxSeconds);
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
    _idleTimer?.cancel();
    await _player.stop();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SettingsPage(settings: s)),
    );
    _idlePaused = false;
    _retryCount = 0;
    _applySettings();
    _applyPower();
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    // Any touch counts as activity for the battery saver idle timer.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _onUserTouch(),
      child: _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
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
          if (_saver)
            const Tooltip(
              message: 'Battery saver on',
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.battery_saver, color: Color(0xFF30A46C)),
              ),
            ),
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
                  if (s.rtspUrl.isNotEmpty && !_idlePaused)
                    const CircularProgressIndicator(),
                  if (_idlePaused)
                    const Icon(Icons.play_circle_outline, size: 56),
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
