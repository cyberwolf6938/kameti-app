import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/strings.dart';

import 'data/store.dart';
import 'screens/splash_screen.dart';
import 'theme/palette.dart';

void main() {
  runApp(const KametiApp());
}

final ThemeData _light = buildKametiTheme(Brightness.light);
final ThemeData _dark = buildKametiTheme(Brightness.dark);

class KametiApp extends StatelessWidget {
  const KametiApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => MaterialApp(
        title: 'Kameti',
        debugShowCheckedModeBanner: false,
        theme: _light,
        darkTheme: _dark,
        themeMode: store.themeMode,
        locale: store.language == AppLanguage.ur ? const Locale('ur') : const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ur')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const SplashScreen(),
      ),
    );
  }
}
