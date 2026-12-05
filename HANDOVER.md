# Handover

## Log perubahan
### 2026-12-05 (v1.0.0)
- Tambah app Android Kotlin `com.gundil.autogate`.
- Tambah video RTSP dengan Media3 ExoPlayer. Pilihan TCP. Sambung semula setiap 3 saat bila ralat.
- Tambah klien Tuya Cloud OpenAPI. Token disimpan dalam memori dan diperbaharui automatik.
- Tambah 4 butang pagar dengan kod DP, nilai dan denyut boleh ubah.
- Tambah skrin Tetapan dengan butang "Uji sambungan".
- Tambah ambil gambar, skrin penuh dan pengesahan buka.
- Tambah GitHub Actions untuk bina APK dan terbit ke release `latest`.

### 2026-12-05
- Tambah `CLAUDE.md` dengan peraturan jawapan STE dan aliran kerja git.
- Tambah `README.md` dan `HANDOVER.md`.

## Status semasa
- APK berjaya dibina (release, ditandatangani).
- Belum diuji pada telefon sebenar, kamera sebenar atau suis Tuya sebenar.

## Nota teknikal
- Kunci tandatangan: `app/autogate.keystore`, kata laluan `autogate`. Kunci ini dalam repo supaya setiap binaan boleh kemas kini app.
- Jika repo jadi awam, tukar kunci dan simpan dalam GitHub Secrets.
- Tetapan (termasuk Access Secret) disimpan dalam SharedPreferences biasa.
- Kawalan Tuya perlukan internet. Tiada kawalan LAN tempatan.
- minSdk 26, targetSdk 35. AGP 8.7.3, Kotlin 2.0.21, Gradle 8.14.3.

## Langkah seterusnya
- Uji pada telefon dengan kamera dan suis sebenar.
- Pertimbang kawalan LAN Tuya (tanpa cloud) jika internet tidak stabil.
- Pertimbang widget skrin utama untuk buka pagar.
- Pertimbang sokongan beberapa kamera.
