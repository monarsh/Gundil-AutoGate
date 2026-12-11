import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Self-update from GitHub releases.
/// CI uploads version.json and the APKs to each release (pre-release and production).
/// The setting "Pre-release updates" selects which releases the app installs.
class Updater {
  static const _api =
      'https://api.github.com/repos/monarsh/Gundil-AutoGate/releases?per_page=30';

  /// Settings key: true = install pre-releases too, false = production only.
  static const prereleaseKey = 'update_prerelease';

  static bool _running = false;
  static DateTime? _lastCheck;

  /// Time between automatic checks.
  static const interval = Duration(hours: 1);

  /// Checks only if the last check is older than [interval].
  static Future<void> checkIfDue(BuildContext context) async {
    final last = _lastCheck;
    if (last != null && DateTime.now().difference(last) < interval) return;
    await check(context);
  }

  /// Checks for a new release. If one exists, asks the user and installs it.
  /// [silent]: show nothing when there is no update or the check fails.
  static Future<void> check(BuildContext context, {bool silent = true}) async {
    if (_running) return;
    _running = true;
    _lastCheck = DateTime.now();
    try {
      final info = await PackageInfo.fromPlatform();
      // Split APKs add an ABI offset (1000, 2000, 4000) to the version code. Remove it.
      final current = (int.tryParse(info.buildNumber) ?? 0) % 1000;
      final sp = await SharedPreferences.getInstance();
      final includePre = sp.getBool(prereleaseKey) ?? true;
      final list = await http
          .get(
            Uri.parse(_api),
            headers: {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 10));
      if (list.statusCode != 200) throw Exception('HTTP ${list.statusCode}');
      final assets = pickRelease(jsonDecode(list.body) as List, includePre);
      if (assets == null) throw Exception('No release found');
      final res = await http
          .get(Uri.parse(assets['version.json']!))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      j['assets'] = assets;
      final latest = (j['versionCode'] as num).toInt();
      final name = j['versionName'].toString();

      if (!context.mounted) return;
      if (latest <= current) {
        if (!silent) _snack(context, 'App is up to date (${info.version}).');
        return;
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Update available'),
          content: Text(
            'Version $name${j['prerelease'] == true ? ' (pre-release)' : ''} is available. '
            'You have ${info.version}.\nInstall it now?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Update'),
            ),
          ],
        ),
      );
      if (ok == true && context.mounted) await _install(context, j);
    } catch (e) {
      if (!silent && context.mounted)
        _snack(context, 'Update check failed: $e');
    } finally {
      _running = false;
    }
  }

  /// Returns the asset URLs (file name -> URL) of the newest release that has
  /// version.json. Skips drafts, and pre-releases if [includePre] is false.
  /// GitHub lists releases newest first.
  static Map<String, String>? pickRelease(List releases, bool includePre) {
    for (final r in releases.cast<Map>()) {
      if (r['draft'] == true) continue;
      if (r['prerelease'] == true && !includePre) continue;
      final assets = <String, String>{
        for (final a in ((r['assets'] as List?) ?? []).cast<Map>())
          a['name'].toString(): a['browser_download_url'].toString(),
      };
      if (assets.containsKey('version.json')) return assets;
    }
    return null;
  }

  static Future<void> _install(
    BuildContext context,
    Map<String, dynamic> j,
  ) async {
    final ota = OtaUpdate();
    final abi = await ota.getAbi();
    final useArm64 = abi == 'arm64-v8a';
    final file = useArm64
        ? 'Gundil-AutoGate-arm64.apk'
        : 'Gundil-AutoGate-universal.apk';
    final sha = (useArm64 ? j['sha256Arm64'] : j['sha256Universal'])
        ?.toString();

    final progress = ValueNotifier<String>('Starting download…');
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('Updating'),
        content: ValueListenableBuilder<String>(
          valueListenable: progress,
          builder: (_, v, _) => Text(v),
        ),
        actions: [
          TextButton(
            onPressed: () {
              ota.cancel();
              Navigator.pop(c);
            },
            child: const Text('Close'),
          ),
        ],
      ),
    );

    try {
      final url = (j['assets'] as Map)[file]?.toString();
      if (url == null) throw Exception('$file is not in the release');
      await for (final ev in ota.execute(
        url,
        destinationFilename: file,
        sha256checksum: (sha == null || sha.isEmpty) ? null : sha,
      )) {
        switch (ev.status) {
          case OtaStatus.DOWNLOADING:
            progress.value = 'Downloading… ${ev.value}%';
          case OtaStatus.INSTALLING:
            progress.value = 'Opening the installer. Tap Install.';
          case OtaStatus.INSTALLATION_DONE:
            progress.value = 'Installed.';
          case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
            progress.value = 'Allow "Install unknown apps" for Gundil AutoGate, then try again.';
          case OtaStatus.CANCELED:
            progress.value = 'Canceled.';
          default:
            progress.value =
                'Update failed: ${ev.status.name} ${ev.value ?? ''}';
        }
      }
    } catch (e) {
      progress.value = 'Update failed: $e';
    }
  }

  static void _snack(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
