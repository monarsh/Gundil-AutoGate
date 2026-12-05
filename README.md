# Gundil AutoGate

App Android untuk kawal autogate. App papar video kamera RTSP secara langsung. App hantar arahan pagar ke suis Smart Life (Tuya).

## Ciri
- Video langsung RTSP. Sambung semula automatik bila strim putus.
- 4 butang pagar: Buka, Tutup, Kunci, Henti.
- Setiap butang hantar satu kod DP Tuya. Contoh: `switch_1`.
- Mod denyut: app hantar `true`, kemudian `false` selepas masa yang ditetapkan.
- Ambil gambar dari video. Gambar masuk ke `Pictures/AutoGate`.
- Skrin penuh (landskap).
- Pengesahan sebelum buka pagar (pilihan).
- Status peranti Smart Life: dalam talian atau luar talian.

## Muat turun APK
- Buka tab **Releases** di GitHub. Muat turun `GundilAutoGate.apk` dari release `latest`.
- GitHub Actions bina APK baru setiap kali kod masuk ke `main`.
- Android 8.0 (API 26) atau lebih baru.

## Tetapan kamera RTSP
1. Buka app. Tekan ikon gear.
2. Isi URL RTSP. Contoh: `rtsp://admin:password@192.168.1.10:554/stream1`.
3. Hidupkan "Guna TCP" jika video tersekat.
4. Guna sub-stream (resolusi rendah) untuk video lebih lancar.

Codec: H.264 paling serasi. H.265 bergantung pada telefon.

## Tetapan Smart Life (Tuya Cloud)
App guna Tuya Cloud OpenAPI. Anda perlu projek Cloud percuma di Tuya IoT Platform.

1. Daftar akaun di https://platform.tuya.com.
2. Pergi ke **Cloud > Development > Create Cloud Project**.
3. Pilih "Smart Home". Pilih pusat data yang sama dengan akaun Smart Life anda.
4. Salin **Access ID** dan **Access Secret** dari tab Overview.
5. Pergi ke tab **Devices > Link App Account**. Imbas kod QR dengan app Smart Life.
6. Salin **Device ID** suis pagar dari senarai peranti.
7. Pastikan API "IoT Core" dan "Smart Home Basic Service" aktif dalam projek.
8. Dalam app AutoGate, isi Pusat data, Access ID, Access Secret dan Device ID.
9. Tekan **Uji sambungan**. App papar senarai kod DP peranti.
10. Isi kod DP untuk setiap butang. Kosongkan kod untuk sembunyi butang.

Ralat biasa:
- `1004 sign invalid`: Access Secret salah.
- `1106 permission deny`: Device ID salah, atau akaun Smart Life belum dipautkan.
- `28841105` atau `No permissions`: langganan API belum aktif atau tamat. Sambung langganan IoT Core di Tuya.
- Peranti tidak dijumpai: pusat data salah. Cuba pusat data lain.

## Contoh tetapan butang
| Jenis suis | Buka | Tutup | Henti | Kunci |
|---|---|---|---|---|
| Suis 4 saluran (remote RF) | `switch_1` / `true` / 1000 | `switch_2` / `true` / 1000 | `switch_3` / `true` / 1000 | `switch_4` / `true` / 1000 |
| Suis 1 saluran (tekan sekali) | `switch_1` / `true` / 1000 | kosong | kosong | kosong |

Format: kod DP / nilai / denyut (ms).

## Bina sendiri
1. Pasang JDK 17 dan Android SDK (API 35).
2. Jalankan `./gradlew assembleRelease`.
3. APK keluar di `app/build/outputs/apk/release/app-release.apk`.

## Struktur kod
- `app/src/main/java/com/gundil/autogate/MainActivity.kt`: video, butang pagar, skrin penuh, gambar.
- `app/src/main/java/com/gundil/autogate/SettingsActivity.kt`: skrin tetapan dan ujian sambungan.
- `app/src/main/java/com/gundil/autogate/TuyaClient.kt`: klien Tuya Cloud OpenAPI (tandatangan HMAC-SHA256).
- `app/src/main/java/com/gundil/autogate/Prefs.kt`: simpan tetapan.
- `.github/workflows/build-apk.yml`: bina APK dan terbit ke release `latest`.

## Fail dokumen
- `README.md`: penerangan projek.
- `HANDOVER.md`: log perubahan dan status serahan.
- `CLAUDE.md`: peraturan kerja Claude.
