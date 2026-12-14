# Releases

Versions follow semantic versioning: `MAJOR.MINOR.PATCH` (https://semver.org).
- **Pre-release** `vX.Y.Z-pre.N`: published for every fix and change. Tagged. Marked "Pre-release" on GitHub.
- **Production** `vX.Y.Z`: published only when the owner asks. It concludes all pre-releases of `X.Y.Z`. Marked "Latest" on GitHub.
- MAJOR: a change that breaks settings or use. MINOR: a new feature. PATCH: a fix.
- Android version code: GitHub run number. Each build is newer than the last.

## Next production: v1.1.0 (not released)
Pre-releases since v1.0.26, newest first.

### v1.1.0-pre.6
- Revert pre.5 (owner request): no Settings > Gate status, no "Gate: open/closed" line, `/multiple-names` parsing as in pre.4.

### v1.1.0-pre.5
- New: Settings > Gate status. Select the switch that reports the gate state, for example "Mode gates Open/Close" (switch_4).
- The home status line shows "Gate: open" or "Gate: closed". If switch ON = open setting: ON gives open, else closed.
- The gate state is read again 2 s after a button press, and with the refresh icon.
- Fix: switch names from Smart Life load from more response formats of `/multiple-names`.

### v1.1.0-pre.4
- Fix: "Camera error: You can force it with '--force-seekable=yes'". The live view stopped and retried.
- Cause: mpv seeks after a property change on a loaded stream. A live RTSP stream cannot seek. The app treated mpv's seek message as fatal.
- The app now stops the player before it sets the stream properties.
- Seek messages are not fatal. Player errors are ignored while video frames arrive.

### v1.1.0-pre.3
- Remove the battery saver mode from pre.2 (Settings > Power, idle stop, sub-stream, saver icon). The app uses less power by default.
- Keep the screen on only with external power (charger, car head unit). On battery the Android screen timeout applies.
- No audio decoding (`aid=no`). The video is muted, so the app does not spend CPU on audio.
- Hardware video decoding is set on explicitly.
- Camera retry backs off: 3, 6, 12 ... up to 60 s. Before pre.2: every 3 s.
- The video stops in the background and while Settings is open.

### v1.1.0-pre.2
- Battery saver (Settings > Power): Auto (on battery or Android battery saver), Always on, or Off.
- Battery saver stops the video after 2 minutes without a touch (configurable). A touch starts it again.
- Battery saver can use a low-resolution sub-stream RTSP URL.
- Battery saver stops the hourly update checks.
- Keep screen on: While charging (default, for car head units), Always, or Off.
- Camera retry backs off: 3, 6, 12 ... up to 60 s (120 s with battery saver). Before: every 3 s.
- The video stops while Settings is open.
- Top bar shows a battery saver icon when the saver is on.

### v1.1.0-pre.1
- New release flow: semantic versioning, a tagged pre-release for every change, production release on request.
- Self-update reads pre-releases. New setting: Settings > App update > "Pre-release updates" (on by default). Off = production only.
- Self-update uses the GitHub releases API and the asset links of the selected release.
- Release notes move from `README.md` to `releases.md`.
- Phones on v1.0.26 or older do not see pre-releases. Install v1.1.0-pre.1 by hand once.

## v1.0.26 (production)
Concluded from all builds v1.0.0 to v1.0.26, before semantic versioning.

#### v1.0.26
- Rule: build all APKs on the GitHub-hosted runner only. No local release builds.

#### v1.0.25
- README: add these release notes. Each new release adds its fixes and changes here.

#### v1.0.24
- Rule: publish a new release after every change, so self-update always finds it.

#### v1.0.23
- Settings: add a Device ID field after Access Secret. Both gate buttons use this device.
- Settings: "Load switches" shows the device name and loads its switches by name.
- Remove the device list ("Load devices"). It did not work.

#### v1.0.21 and v1.0.22
- README: add portrait and landscape screenshots with a fake RTSP camera.
- Fix an analyzer warning in the screenshot test.

#### v1.0.20
- Settings > Backup: import and export all settings (file, copy and paste).
- CI runs the tests before each build.

#### v1.0.19
- Landscape layout for car head units: video on the left, gate buttons on the right.

#### v1.0.17 and v1.0.18
- Each build publishes a release with tag `v1.0.<n>` and release notes.
- Self-update reads the release marked Latest.
- Remove the old `latest` tag release from CI.

#### v1.0.15 and v1.0.16
- Rebuilds with no code change (self-update test, universal APK).

#### v1.0.14
- Check for update every hour and on return to the app.
- Add an update button to the top bar.

#### v1.0.13
- Fix: arm64 phones did not see updates (version code offset).

#### v1.0.12
- Add self-update from GitHub releases.

#### v1.0.0 (before version numbers)
- Flutter app: RTSP camera, Smart Life (Tuya) gate buttons, snapshot, fullscreen.
- Button A (double gate) and Button B (single gate) with remote symbols, both blue.
- New logo, launcher icons and splash screen.
- Select Tuya switch by name. Signed release APKs (arm64 and universal).
