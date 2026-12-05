# Gundil AutoGate

<img src="assets/logo.png" width="128" alt="Gundil AutoGate logo">

Flutter app for Android to control an autogate. The app shows a live RTSP camera view. The app sends gate commands to a Smart Life (Tuya) switch.

## Features
- Live RTSP video (media_kit / libmpv). Automatic reconnect when the stream drops.
- 2 gate buttons, as on the gate remote. Each button shows the remote symbol only, no text.
  - Button A: double gate (both leaves). Default DP `switch_1`.
  - Button B: single gate (one leaf). Default DP `switch_2`.
- Each button sends one Tuya DP code. Example: `switch_1`.
- Pulse mode: the app sends `true`, then `false` after the set time.
- Snapshot from the video. Snapshots go to the `AutoGate` album.
- Fullscreen (landscape). Double-tap or Back to exit.
- Optional confirmation before a gate button sends.
- Smart Life device status: online or offline.

## Download the APK
- Open **Releases** on GitHub. Open the `latest` release.
- Download `Gundil-AutoGate-arm64.apk` (about 31 MB) for most phones.
- Download `Gundil-AutoGate-universal.apk` (about 94 MB) if the arm64 APK does not install.
- All APKs are signed release builds. Each new APK installs as an update.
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
6. Copy the **Device ID** of the gate switch.
7. Make sure the "IoT Core" API service is active in the project.
8. In AutoGate, enter the data center, Access ID, Access Secret and Device ID.
9. Tap **Test connection**. The app shows the DP codes of the device.
10. Enter a DP code for each button. Leave the code empty to hide the button.

Common errors:
- `1004 sign invalid`: wrong Access Secret.
- `1106 permission deny`: wrong Device ID, or the Smart Life account is not linked.
- `28841105` or `No permissions`: the API subscription is not active or expired. Extend IoT Core in Tuya.
- Device not found: wrong data center. Try another data center.

## Button examples
| Switch type | Button A (double gate) | Button B (single gate) |
|---|---|---|
| 2-channel switch (RF remote) | `switch_1` / `true` / 1000 | `switch_2` / `true` / 1000 |
| 1-channel switch (single push) | `switch_1` / `true` / 1000 | empty |

Format: DP code / value / pulse (ms).

## Build
1. Install Flutter (stable) and the Android SDK.
2. Run `flutter pub get`.
3. Run `flutter build apk --release --split-per-abi` for small APKs (one per CPU type).
4. Run `flutter build apk --release` for one universal APK.
5. The APKs are in `build/app/outputs/flutter-apk/`.
6. Check the signature: `apksigner verify --print-certs <apk>`.

## Code structure
- `lib/main.dart`: app start and theme.
- `lib/home_page.dart`: video, gate buttons, fullscreen, snapshot.
- `lib/gate_icons.dart`: gate symbols for Button A and Button B.
- `assets/logo.png`: app logo (1024 px).
- `android/app/src/main/res/mipmap-*`: launcher icons (normal, round, adaptive).
- `lib/settings_page.dart`: settings screen and connection test.
- `lib/settings.dart`: stored settings (SharedPreferences).
- `lib/tuya.dart`: Tuya Cloud OpenAPI client (HMAC-SHA256 signature).
- `android/`: Android project. Signing key: `android/app/autogate.keystore`.
- `.github/workflows/build-apk.yml`: builds the APK and publishes the `latest` release.

## Documents
- `README.md`: project description.
- `HANDOVER.md`: change log and handover status.
- `CLAUDE.md`: Claude work rules.
