// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the README screenshots with a fake RTSP camera image.
// Run: flutter test --update-goldens test_screenshots/
// Output: docs/screenshots/*.png
import 'dart:io';

import 'package:autogate/home_page.dart';
import 'package:autogate/main.dart';
import 'package:autogate/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFont(String family, List<String> files) async {
  final fonts = '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter'}/bin/cache/artifacts/material_fonts';
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File('$fonts/$f').readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _loadFont('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
    await _loadFont('MaterialIcons', ['MaterialIcons-Regular.otf']);
  });

  Future<void> shot(WidgetTester t, String name, Size logical, double dpr) async {
    SharedPreferences.setMockInitialValues({
      'rtsp_url': 'rtsp://cam.local/stream1',
      'btn_a_device_name': 'Gate Controller',
      'btn_b_device_name': 'Gate Controller',
    });
    final settings = await AppSettings.load();
    t.view.physicalSize = logical * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);

    final cam = Image.file(File('test_screenshots/fake_cam.png'), fit: BoxFit.contain);
    await t.runAsync(() async {
      await precacheImage(FileImage(File('test_screenshots/fake_cam.png')), t.binding.rootElement!);
      await precacheImage(const AssetImage('assets/logo.png'), t.binding.rootElement!);
    });
    await t.pumpWidget(
      AutoGateApp(
        settings: settings,
        home: HomePage(
          settings: settings,
          demoVideo: cam,
          demoStatus: 'Gate Controller: online',
        ),
      ),
    );
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../docs/screenshots/$name.png'));
  }

  testWidgets('portrait phone', (t) => shot(t, 'portrait', const Size(412, 892), 2));
  testWidgets('landscape car', (t) => shot(t, 'landscape', const Size(1024, 600), 1.5));
}
