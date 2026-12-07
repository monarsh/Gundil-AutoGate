# Gundil AutoGate

<img src="assets/logo.png" width="128" alt="Gundil AutoGate logo">

Flutter app for Android to control an autogate. The app shows a live RTSP camera view. The app sends gate commands to a Smart Life (Tuya) switch.

## Screenshots
The camera image is a fake RTSP feed for the screenshots.

| Portrait (phone) | Landscape (car head unit) |
|---|---|
| <img src="docs/screenshots/portrait.png" width="280" alt="Portrait mode"> | <img src="docs/screenshots/landscape.png" width="520" alt="Landscape mode"> |

Make new screenshots: run `flutter test --update-goldens test_screenshots/`.

## Release notes
Newest first. Each release lists its fixes and changes.

### v1.0.26
- Rule: build all APKs on the GitHub-hosted runner only. No local release builds.

### v1.0.25
- README: add these release notes. Each new release adds its fixes and changes here.

### v1.0.24
- Rule: publish a new release after every change, so self-update always finds it.

### v1.0.23
- Settings: add a Device ID field after Access Secret. Both gate buttons use this device.
- Settings: "Load switches" shows the device name and loads its switches by name.
- Remove the device list ("Load devices"). It did not work.

### v1.0.21 and v1.0.22
- README: add portrait and landscape screenshots with a fake RTSP camera.
- Fix an analyzer warning in the screenshot test.

### v1.0.20
- Settings > Backup: import and export all settings (file, copy and paste).
- CI runs the tests before each build.

### v1.0.19
- Landscape layout for car head units: video on the left, gate buttons on the right.

### v1.0.17 and v1.0.18
- Each build publishes a release with tag `v1.0.<n>` and release notes.
- Self-update reads the release marked Latest.
- Remove the old `latest` tag release from CI.

### v1.0.15 and v1.0.16
- Rebuilds with no code change (self-update test, universal APK).

### v1.0.14
- Check for update every hour and on return to the app.
- Add an update button to the top bar.

### v1.0.13
- Fix: arm64 phones did not see updates (version code offset).

### v1.0.12
- Add self-update from GitHub releases.

### v1.0.0 (before version numbers)
- Flutter app: RTSP camera, Smart Life (Tuya) gate buttons, snapshot, fullscreen.
- Button A (double gate) and Button B (single gate) with remote symbols, both blue.
- New logo, launcher icons and splash screen.
- Select Tuya switch by name. Signed release APKs (arm64 and universal).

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
- Import and export all settings: to a JSON file, or by copy and paste.
- Landscape layout for car head units and tablets: video on the left, gate buttons stacked on the right.
- Optional confirmation before a gate button sends.
- Self-update: the app checks GitHub for a new release at start and every hour, then downloads and installs it.
- Smart Life device status: online or offline, for each device the buttons use.

## Download the APK
- Open **Releases** on GitHub. Open the release marked **Latest** (tag `v1.0.<n>`).
- Direct link: https://github.com/monarsh/Gundil-AutoGate/releases/latest
- Download `Gundil-AutoGate-arm64.apk` (about 31 MB) for most phones.
- Download `Gundil-AutoGate-universal.apk` (about 94 MB) if the arm64 APK does not install.
- All APKs are signed release builds. Each new APK installs as an update.

## Self-update
1. The app checks the latest release for `version.json` at start and every hour while open. After the app returns from the background, it checks if an hour passed.
2. If `versionCode` is higher than the app build number (without the split-APK ABI offset), the app shows "Update available".
3. Tap **Update**. The app downloads the arm64 APK (or the universal APK on other CPUs).
4. The app checks the SHA-256 of the download.
5. Allow "Install unknown apps" for Gundil AutoGate the first time.
6. Tap **Install** in the Android installer.

Check by hand: tap the update icon in the top bar, or Settings > App update > **Check for update**.
CI sets the version: build number = GitHub run number, version name = `1.0.<run number>`.

## Backup settings
1. Open Settings > Backup.
2. Tap **Export to file** to save a JSON file. Or tap **Copy** to copy the settings as text.
3. On the other device, tap **Import from file**, or copy the text and tap **Paste**.
4. Confirm. The import replaces all settings, then the home screen reloads.

The export includes the Tuya Access Secret. Keep the file private.

## Releases
- APKs are built only on the GitHub-hosted runner (`ubuntu-latest`).
- Each CI build makes a release with tag `v1.0.<run number>`, release notes and the APKs.
- That release is marked **Latest**. The app reads updates from `releases/latest/download/`.
- Every change pushed to `main` publishes a new release, so self-update always gets it.
- Start a release by hand: GitHub > Actions > Build APK > **Run workflow**.
- GitHub Actions builds a new APK for each push to `main`.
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
- `lib/updater.dart`: self-update from the latest GitHub release.
- `lib/tuya.dart`: Tuya Cloud OpenAPI client (HMAC-SHA256 signature).
- `android/`: Android project. Signing key: `android/app/autogate.keystore`.
- `.github/workflows/build-apk.yml`: builds the APKs, writes `version.json` and publishes the release `v1.0.<n>`.

## Documents
- `README.md`: project description.
- `HANDOVER.md`: change log and handover status.
- `CLAUDE.md`: Claude work rules.
