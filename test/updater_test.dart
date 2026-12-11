import 'package:autogate/updater.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> rel(
  String tag, {
  bool pre = false,
  bool draft = false,
  bool json = true,
}) => {
  'tag_name': tag,
  'prerelease': pre,
  'draft': draft,
  'assets': [
    if (json)
      {
        'name': 'version.json',
        'browser_download_url': 'https://x/$tag/version.json',
      },
    {
      'name': 'Gundil-AutoGate-arm64.apk',
      'browser_download_url': 'https://x/$tag/arm64.apk',
    },
  ],
};

void main() {
  final list = [
    rel('v1.2.0-pre.1', draft: true),
    rel('v1.1.0-pre.2', pre: true),
    rel('v1.1.0-pre.1', pre: true),
    rel('v1.0.26'),
  ];

  test('pre-release channel picks the newest pre-release', () {
    expect(
      Updater.pickRelease(list, true)!['version.json'],
      'https://x/v1.1.0-pre.2/version.json',
    );
  });

  test('production channel skips pre-releases', () {
    expect(
      Updater.pickRelease(list, false)!['version.json'],
      'https://x/v1.0.26/version.json',
    );
  });

  test('release without version.json is skipped', () {
    expect(
      Updater.pickRelease([
        rel('v2', json: false),
        rel('v1'),
      ], true)!['version.json'],
      'https://x/v1/version.json',
    );
    expect(Updater.pickRelease([], true), isNull);
  });
}
