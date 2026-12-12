# Gundil AutoGate

<img src="assets/logo.png" width="128" alt="Gundil AutoGate logo">

Flutter app for Android to control an autogate. The app shows a live RTSP camera view. The app sends gate commands to a Smart Life (Tuya) switch.

## Screenshots
The camera image is a fake RTSP feed for the screenshots.

| Portrait (phone) | Landscape (car head unit) |
|---|---|
| <img src="docs/screenshots/portrait.png" width="280" alt="Portrait mode"> | <img src="docs/screenshots/landscape.png" width="520" alt="Landscape mode"> |

Make new screenshots: run `flutter test --update-goldens test_screenshots/`.

## Releases and versions
See [releases.md](releases.md) for all release notes.

## Features
- Live RTSP video (media_kit / libmpv). Automatic reconnect when the stream drops.
- 2 gate buttons, as on the gate remote. Each button shows the remote symbol only, no text. Both buttons are blue.
  - Left: Button B, single gate (one leaf).
  - Right: Button A, double gate (both leaves).
- Enter one Smart Life Device ID. Select the switch for each button by name.
- Each button sends one Tuya DP code. Example: `switch_1`.
- Pulse mode: the app sends `true`, then `false` after the set time.
- Snapshot from the video. Snapshots go to the `AutoGate` album.
- Fullscreen (landscape). Double-tap or Back to exit.
- Power management: battery saver, idle video stop, sub-stream, keep screen on while charging.
- Import and export all settings: to a JSON file, or by copy and paste.
- Landscape layout for car head units and tablets: video on the left, gate buttons stacked on the right.
- Optional confirmation before a gate button sends.
- Self-update: the app checks GitHub for a new release at start and every hour, then downloads and installs it.
- Smart Life device status: online or offline, for each device the buttons use.

## Download the APK
- Production: open the release marked **Latest** (tag `vX.Y.Z`): https://github.com/monarsh/Gundil-AutoGate/releases/latest
- Pre-release (newest changes): open the newest release marked **Pre-release** (tag `vX.Y.Z-pre.N`): https://github.com/monarsh/Gundil-AutoGate/releases
- Download `Gundil-AutoGate-arm64.apk` (about 31 MB) for most phones.
- Download `Gundil-AutoGate-universal.apk` (about 94 MB) if the arm64 APK does not install.
- All APKs are signed release builds. Each new APK installs as an update.

## Self-update
1. The app reads the GitHub releases list at start and every hour while open. After the app returns from the background, it checks if an hour passed.
   - "Pre-release updates" on (default): the newest release, pre-release or production.
   - "Pre-release updates" off: the newest production release only.
2. If `versionCode` is higher than the app build number (without the split-APK ABI offset), the app shows "Update available".
3. Tap **Update**. The app downloads the arm64 APK (or the universal APK on other CPUs).
4. The app checks the SHA-256 of the download.
5. Allow "Install unknown apps" for Gundil AutoGate the first time.
6. Tap **Install** in the Android installer.

Check by hand: tap the update icon in the top bar, or Settings > App update > **Check for update**.
Change the channel: Settings > App update > **Pre-release updates**.

## Power and battery saver
Settings > Power:
- **Battery saver**: Auto (default), Always on, or Off.
  - Auto turns on when the device runs on battery, or when Android battery saver is on.
  - A car head unit with no battery counts as external power, so Auto stays off there.
- With battery saver on:
  - The video stops after the idle time without a touch (default 2 minutes, 0 = never). Tap to start it again.
  - The app uses the **sub-stream RTSP URL**, if set (for example `.../stream2`, low resolution).
  - The app checks for updates only at start and by hand.
  - The top bar shows a green battery saver icon.
- **Keep screen on**: While charging (default), Always, or Off.
- Always: the video stops in the background and while Settings is open.
- Always: a broken camera stream retries at 3, 6, 12 ... seconds, up to 60 s (120 s with battery saver).

## Backup settings
1. Open Settings > Backup.
2. Tap **Export to file** to save a JSON file. Or tap **Copy** to copy the settings as text.
3. On the other device, tap **Import from file**, or copy the text and tap **Paste**.
4. Confirm. The import replaces all settings, then the home screen reloads.

The export includes the Tuya Access Secret. Keep the file private.

## Releases
- Versions follow semantic versioning. See [releases.md](releases.md).
- The target version is `version:` in `pubspec.yaml` (for example `1.1.0`).
- Each push to `main` publishes a tagged pre-release `vX.Y.Z-pre.N`.
- Production `vX.Y.Z`: GitHub > Actions > Build APK > **Run workflow** > tick **production**. Only on the owner's request.
- After a production release, raise `version:` in `pubspec.yaml`. CI refuses a version that is already production.
- Android version code: GitHub run number. Version name: the release version.
- APKs are built on the GitHub-hosted runner (`ubuntu-latest`), because the repository is public.
- Android 7.0 (API 24) or newer.

## RTSP camera setup
1. Open the app. Tap the gear icon.
2. Enter the RTSP URL. Example: `rtsp://admin:password@192.168.1.10:554/stream1`.
3. Keep "Use TCP" on. Turn it off only if the camera needs UDP.
4. Use the sub-stream (low resolution) for smoother video.

H.264 and H.265 both work.

## Smart Life (Tuya Cloud) setup
The app uses the Tuya Cloud OpenAPI. You need a free Cloud project on the Tuya IoT Platform.

1. Register at https://platform.tuya.com.
2. Go to **Cloud > Development > Create Cloud Project**.
3. Select "Smart Home". Select the data center of your Smart Life account.
4. Copy the **Access ID** and **Access Secret** from the Overview tab.
5. Go to **Devices > Link App Account**. Scan the QR code with the Smart Life app.
6. Make sure the "IoT Core" API service is active in the project.
7. Copy the **Device ID** of the gate controller from **Devices** in the Tuya project.
8. In AutoGate, open Settings. Enter the data center, Access ID, Access Secret and Device ID.
9. Tap **Load switches**. The app shows the device name and loads its switches by name.
10. For each gate button, select the **Switch** by name. Select "None" to hide a button. Tap **Save**.

Switch names come from the Smart Life app. Rename a switch channel in Smart Life to change its name here.
If the switch list does not load, open **Advanced** and enter the DP code by hand.

Common errors:
- `1004 sign invalid`: wrong Access Secret.
- `1106 permission deny`: wrong Device ID, or the Smart Life account is not linked.
- `28841105` or `No permissions`: the API subscription is not active or expired. Extend IoT Core in Tuya.
- Device not found: wrong data center. Try another data center.

## Button examples
| Gate controller | Button A (double gate) | Button B (single gate) |
|---|---|---|
| 2-channel switch | Switch "Switch 1", pulse 1000 | Switch "Switch 2", pulse 1000 |
| 1-channel switch | Switch "Switch 1", pulse 1000 | None |

## Build
1. Install Flutter (stable) and the Android SDK.
2. Run `flutter pub get`.
3. Run `flutter test`.
4. Run `flutter build apk --release --split-per-abi` for small APKs (one per CPU type).
5. Run `flutter build apk --release` for one universal APK.
6. The APKs are in `build/app/outputs/flutter-apk/`.
7. Check the signature: `apksigner verify --print-certs <apk>`.

## Code structure
- `lib/main.dart`: app start and theme.
- `lib/home_page.dart`: video, gate buttons, fullscreen, snapshot.
- `lib/gate_icons.dart`: gate symbols for Button A and Button B.
- `assets/logo.png`: app logo (1024 px).
- `android/app/src/main/res/mipmap-*`: launcher icons (normal, round, adaptive).
- `lib/settings_page.dart`: settings screen and connection test.
- `lib/settings.dart`: stored settings (SharedPreferences), import and export.
- `test/settings_backup_test.dart`: export and import test.
- `test_screenshots/`: README screenshot test and the fake camera image (`fake_cam.png`).
- `docs/screenshots/`: README screenshots.
- `lib/power.dart`: battery state, battery saver and keep-screen-on rules.
- `lib/updater.dart`: self-update from GitHub releases (pre-release or production).
- `lib/tuya.dart`: Tuya Cloud OpenAPI client (HMAC-SHA256 signature).
- `android/`: Android project. Signing key: `android/app/autogate.keystore`.
- `.github/workflows/build-apk.yml`: tests, builds the APKs, writes `version.json` and publishes a pre-release or a production release.
- `test/updater_test.dart`: release selection test.
- `test/power_test.dart`: battery saver rules test.

## Documents
- `README.md`: project description.
- `releases.md`: release notes (pre-releases and production).
- `HANDOVER.md`: handover status and change log.
- `CLAUDE.md`: Claude work rules.
