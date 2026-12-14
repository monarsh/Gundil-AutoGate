# Handover

## Current status (read this first)
- App: Flutter Android app `com.gundil.autogate`. RTSP camera view and 2 Tuya (Smart Life) gate buttons.
- Repository: `monarsh/Gundil-AutoGate`, public. Work on `main`. Rules: `CLAUDE.md`.
- Last production release: v1.0.26 (before semantic versioning).
- Next production: v1.1.0 (target in `pubspec.yaml`). Pre-releases: v1.1.0-pre.N. Notes: `releases.md`.
- CI: `.github/workflows/build-apk.yml` on the GitHub-hosted runner.
  - Push to `main`: tagged pre-release `vX.Y.Z-pre.N`.
  - Run workflow with `production=true`: production `vX.Y.Z`, marked Latest.
- Self-update: GitHub releases API. Setting "Pre-release updates" (default on).
- Power: `lib/power.dart` (packages `battery_plus`, `wakelock_plus`). No power settings. Screen on only with external power.
- Phones on v1.0.26 or older do not see pre-releases. They need one manual install of v1.1.0-pre.1 or newer.
- Player errors: `isFatalPlayerError` in `lib/home_page.dart` ignores mpv seek messages. Errors are ignored while frames arrive.
- Not tested on a real phone with a real camera and Tuya switch.
- Open points: signing key is in the public repo; switch list API not tested with a real Tuya project.

## Technical notes
- Signing key: `android/app/autogate.keystore`, password `autogate`. The key is in the repo so every build can update the app.
- The repo is public. Anyone can read the signing key and sign an APK as this app. Self-update only downloads from this repo, so the risk is low. For more safety, make a new key, keep it in GitHub Secrets and remove it from the repo.
- Settings (including Access Secret) are in SharedPreferences, not encrypted.
- Tuya control needs internet. No local LAN control.
- Flutter 3.50.2, Dart 3.14.2.
- The video stops when the app goes to the background and starts again on resume.

## Next steps
- Test on a phone with a real camera and switch.
- Consider Tuya local LAN control (no cloud) for unstable internet.
- Consider a home screen widget to open the gate.
- Consider support for more than one camera.

## Change log
### 2026-12-14 (revert gate status, v1.1.0-pre.6)
- Owner: pre.5 gate status is not what they want. Reverted commit 6a38395. Code is as in pre.4.
- Open: the owner wants the "Mode gates Open/Close" switch (switch_4) in an if/else condition. The exact logic is not clear yet. Ask before the next change.

### 2026-12-14 (gate status switch, v1.1.0-pre.5)
- Owner's Smart Life device has 4 channels: "2 Gate", "1 Gate", "1 Gate", "Mode gates Open/Close".
- Owner wants the mode switch as a gate status in an if/else, not as a switch list on the home screen.
- Added Settings > Gate status (status switch, "Switch ON means gate open"). Home status line shows "Gate: open/closed".
- `TuyaClient.parseNames` reads list, map and wrapped-list results of `/multiple-names`. `TuyaClient.switchStates` reads bool DPs.
- Tests: `test/gate_state_test.dart`, `test/tuya_names_test.dart`.

### 2026-12-13 (camera seek error fix, v1.1.0-pre.4)
- Owner report: "Camera error: You can force it with '--force-seekable=yes'" on the live view.
- Cause: media_kit forwards mpv `cplayer` error logs to `stream.error`. A seek on a live RTSP stream logs this message. Setting properties (such as `aid`) on a loaded stream makes mpv seek.
- Fix: `_startVideo` stops the player before `setProperty`. `_onPlayerError` ignores seek messages and all errors while video is ready.
- Test: `test/player_error_test.dart`.

### 2026-12-12 (power use without a saver mode, v1.1.0-pre.3)
- The owner wants lower power use, not a battery saver mode. Remove all pre.2 saver code and settings.
- Removed: `SaverMode`, `ScreenMode`, `PowerState`, Settings > Power, idle stop, sub-stream URL, saver icon.
  Old keys `power_saver`, `power_screen`, `power_idle_minutes`, `power_rtsp_url` may stay in settings. The app ignores them.
- `PowerMonitor` now only watches the power source. Wakelock on with external power, off on battery and in the background.
- Player: `aid=no` (no audio decoding). `VideoControllerConfiguration(enableHardwareAcceleration: true)`.
- Kept from pre.2: retry back-off (max 60 s), player stop while Settings is open.

### 2026-12-12 (power management, v1.1.0-pre.2)
- New `lib/power.dart`: `PowerMonitor` watches battery state and Android battery saver. `PowerState` holds the rules.
- Battery state "unknown" counts as external power (head units without battery).
- Settings keys: `power_saver` (auto/on/off), `power_screen` (charging/always/off), `power_idle_minutes` (default 2), `power_rtsp_url`.
- Home: idle timer stops the player with saver on. `Listener` on the whole page resets it. Touch resumes the video.
- Home: saver uses `power_rtsp_url` if set. Saver change restarts the stream.
- Home: wakelock follows "Keep screen on". Wakelock off when the app goes to the background.
- Home: retry back-off 3 s doubling, max 60 s (120 s saver). Reset on first video frame and on resume.
- Home: player stops while Settings is open. Hourly update check skipped with saver on.
- Tests: `test/power_test.dart`. Version target stays 1.1.0 (new features, MINOR).

### 2026-12-11 (semantic versioning and pre-releases, v1.1.0-pre.1)
- New rules in `CLAUDE.md`: semantic versioning, a tagged pre-release for every change, production only on request.
- CI: target version from `pubspec.yaml` (now 1.1.0). Push makes `vX.Y.Z-pre.N` (GitHub pre-release, not Latest).
- CI: workflow_dispatch input `production` makes `vX.Y.Z` (marked Latest). CI fails if `vX.Y.Z` already exists.
- CI: release body comes from `releases.md` (pre-release section or production section).
- CI: `concurrency: release`, so two builds do not take the same pre-release number.
- Self-update: reads `api.github.com/repos/.../releases`, picks the newest release with `version.json`.
  Setting "Pre-release updates" off skips pre-releases. Tests: `test/updater_test.dart`.
- Release notes move from `README.md` to `releases.md`. Old notes are the v1.0.26 production section.

### 2026-12-07 (GitHub-hosted runner only, v1.0.26)
- `CLAUDE.md`: build APKs only on the GitHub-hosted runner. Claude sessions download the APK from the release.
- The workflow already uses `runs-on: ubuntu-latest`. No workflow change.

### 2026-12-07 (release notes in README)
- `README.md` has a "Release notes" section. Each release adds its fixes and changes there.
- `CLAUDE.md`: rule 9 and 10 for release notes and version numbers.

### 2026-12-07 (release rule)
- `CLAUDE.md`: publish a new release after every change without asking. Self-update only sees published releases.

### 2026-12-07 (Device ID field)
- The device list did not work for the user. Remove "Load devices" and the device dropdown.
- Add a Device ID field after Access Secret. Both gate buttons use this device.
- "Load switches" reads the device name (`GET /v1.0/devices/{id}`) and its switches.
- Each button selects a switch by name. Advanced keeps DP code and value.
- Storage: shared key `tuya_device_id`. Each button also stores the ID and the name. Older per-button IDs fill the field if it is empty.
- Remove `TuyaDevice` and `listDevices()` from `lib/tuya.dart`.

### 2026-12-06 (README screenshots)
- Add portrait and landscape screenshots to `README.md` (`docs/screenshots/`).
- Screenshots use a fake RTSP camera image (`test_screenshots/fake_cam.png`, drawn as SVG, rendered with Chromium).
- `test_screenshots/readme_screenshots_test.dart` renders the screens with Roboto and Material Icons from the Flutter SDK.
- `HomePage` has a demo mode (`demoVideo`, `demoStatus`) for screenshots only. Demo mode makes no player, Tuya or update calls.
- CI does not run `test_screenshots/`. Font rendering differs between machines.
- The analyzer does not see `test_screenshots/` as a test folder. The file ignores `invalid_use_of_visible_for_testing_member`.

### 2026-12-06 (import and export settings)
- Settings > Backup: Export to file, Import from file, Copy, Paste.
- Format: JSON `{"app": "gundil-autogate", "format": 1, "exported": ..., "settings": {...}}`. `settings` holds all SharedPreferences keys.
- Import checks the `app` and `format` fields, asks for confirmation, replaces all settings, then closes Settings.
- The export includes the Access Secret. The app warns the user.
- Package `file_picker` saves and opens files (Android storage dialog).
- Add `test/settings_backup_test.dart`. CI runs `flutter test` before the build.

### 2026-12-06 (landscape for Android car head units)
- Landscape layout: video and toolbar on the left, gate buttons stacked on the right (30% of the width, 200 to 360 px).
- The gate symbol size follows the button size, so short screens (for example 1024 x 600) fit.
- Smaller top bar in landscape (44 px).
- Settings form has a maximum width of 720 px on wide screens.
- Portrait layout does not change.
- Most car head units use 32-bit CPUs (armeabi-v7a). Use `Gundil-AutoGate-universal.apk`. Self-update selects it.
- Not tested on a real car head unit.

### 2026-12-06 (remove old tag `latest`)
- All phones run 1.0.17 or newer. Delete the release and tag `latest`.
- CI no longer updates the tag `latest`.
- Apps 1.0.13 to 1.0.16 can no longer self-update. Install a new APK by hand on those phones.

### 2026-12-06 (version tags)
- CI makes one GitHub release per build, with tag `v1.0.<run number>` and generated release notes.
- The versioned release is marked Latest. The tag points to the built commit.
- Self-update URL: `releases/latest/download/` (follows the release marked Latest).
- CI still updates the tag `latest` (not marked Latest) for apps 1.0.13 to 1.0.16.
- Remove the tag `latest` after all phones run 1.0.17 or newer.

### 2026-12-06 (hourly update check)
- The app checks for an update at start, every hour while open, and on return from the background if an hour passed.
- Add an update icon to the top bar for a manual check.
- The last check time is in memory only. A new app start always checks.

### 2026-12-06 (self-update fix)
- Fix: split APKs add an ABI offset to the version code (arm64: +2000). The app now compares `buildNumber % 1000`.
- Without this fix, arm64 phones never saw an update.
- Limit: the run number must stay below 1000. After that, change the offset rule.
- Verified: release 1.0.12 has `version.json`, the arm64 APK SHA-256 matches, and the signer is `CN=Gundil AutoGate`.

### 2026-12-06 (self-update)
- Add self-update (`lib/updater.dart`, package `ota_update`).
- At start, the app reads `version.json` from the GitHub `latest` release.
- If the release is newer, the app asks, downloads the APK, checks SHA-256 and opens the installer.
- APK choice: arm64 APK on arm64 phones, universal APK on other CPUs.
- Settings shows the app version and a "Check for update" button.
- CI sets build number = run number, version name = `1.0.<run number>`, and uploads `version.json`.
- Local builds use build number 1 (from `pubspec.yaml`), so a CI release always updates them.
- New permission: `REQUEST_INSTALL_PACKAGES`. New FileProvider for the downloaded APK.
- Core library desugaring is on (needed by `ota_update`).

### 2026-12-06 (swap button positions)
- Button B (single gate) is now on the left. Button A (double gate) is now on the right.
- Settings shows the buttons in the same order.
- Saved settings stay (storage keys `a` and `b` did not change).

### 2026-12-05 (button colour)
- Both gate buttons use a blue background (`#2F7DF6`). Button B was green.

### 2026-12-05 (Tuya device and switch by name)
- Settings: tap "Load devices", then select the device and switch by name for each button.
- Each button stores its own device (ID and name) and switch (DP code and name).
- Device list: `GET /v2.0/cloud/thing/device`. Fallback: `GET /v1.0/iot-01/associated-users/devices`.
- Switch list: Boolean functions from `GET /v1.0/devices/{id}/functions`, or Boolean DPs from status.
- Switch names: `GET /v1.0/devices/{id}/multiple-names` (names set in Smart Life). Fallback: function name.
- "Advanced" keeps manual Device ID, DP code and value.
- The old single Device ID is used as the default device for both buttons.
- Remove the "Test connection" button. "Load devices" does the same check.
- Status line shows the device name and switch name.

### 2026-12-05 (new logo and icon)
- New logo: white double gate with amber signal arcs on a blue-to-teal gradient.
- New launcher icons: normal, round and adaptive (Android 8+), with a monochrome layer (Android 13+).
- New splash: dark blue background with the app icon.
- The app bar shows the logo next to the app name.
- Icons were drawn as SVG and rendered to PNG with Chromium (Playwright).

### 2026-12-05 (Button A and Button B)
- Match the gate remote: Button A = double gate (left), Button B = single gate (right).
- Remove the button text. Each button shows a gate symbol only (`lib/gate_icons.dart`).
- Default DP codes: Button A `switch_1`, Button B `switch_2`.
- New storage keys `a` and `b`. Enter the button settings again after the update.

### 2026-12-05 (Single gate and Double gate)
- Rename Open to "Single gate" (`switch_1`). Rename Close to "Double gate" (`switch_2`).
- New icons: door for Single gate, sliding door for Double gate.
- The confirmation setting now applies to both gate buttons.
- Storage keys stay `open` and `close`, so saved settings stay.

### 2026-12-05 (remove Lock and Stop)
- Remove the Lock and Stop buttons. The app has 2 gate buttons: Open (`switch_1`) and Close (`switch_2`).
- Old saved settings for Lock and Stop are ignored.

### 2026-12-05 (APK file names)
- Rename APK files: `Gundil-AutoGate-arm64.apk` and `Gundil-AutoGate-universal.apk`.

### 2026-12-05 (v1.0.0, signed release APK)
- Build signed release APKs: arm64 (31 MB) and universal (94 MB).
- Signer: `CN=Gundil AutoGate`, SHA-256 `bb485a04114db4f7e1970763f1e3d974bd8f3b0ef1dcc16ce2b15414745f3a74`.
- CI publishes `Gundil-AutoGate-arm64.apk` and `Gundil-AutoGate-universal.apk` to the `latest` release.

### 2026-12-05 (v1.0.0, Flutter)
- Replace the native Kotlin app with a Flutter app. Same features. Same application ID `com.gundil.autogate`. Same signing key.
- Use media_kit (libmpv) for RTSP. Settings: `rtsp-transport` tcp/udp, `cache=no`, `network-timeout=8`.
- Port the Tuya Cloud OpenAPI client to Dart (`http`, `crypto`).
- Save snapshots with `gal` to the `AutoGate` album.
- Change the app text and documents to English.
- Change the CI workflow to build with Flutter.

### 2026-12-05 (v1.0.0, Kotlin)
- Add native Android app with RTSP video and Tuya control. Replaced by Flutter on the same day.

### 2026-12-05
- Add `CLAUDE.md`, `README.md` and `HANDOVER.md`.
