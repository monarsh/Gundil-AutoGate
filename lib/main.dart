import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import 'home_page.dart';
import 'settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final settings = await AppSettings.load();
  runApp(AutoGateApp(settings: settings));
}

class AutoGateApp extends StatelessWidget {
  const AutoGateApp({super.key, required this.settings, this.home});

  final AppSettings settings;

  /// Other home screen (README screenshots).
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gundil AutoGate',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF2F7DF6),
        scaffoldBackgroundColor: const Color(0xFF121418),
      ),
      home: home ?? HomePage(settings: settings),
    );
  }
}
