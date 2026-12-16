import 'package:flutter/material.dart';

import 'screens/splash_screen.dart';
import 'theme/palette.dart';

void main() {
  runApp(const KametiApp());
}

class KametiApp extends StatelessWidget {
  const KametiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kameti',
      debugShowCheckedModeBanner: false,
      theme: buildKametiTheme(Brightness.light),
      darkTheme: buildKametiTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: const SplashScreen(),
    );
  }
}
