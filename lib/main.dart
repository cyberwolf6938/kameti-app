import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'ads/ads.dart';
import 'data/firebase_store.dart';
import 'data/mock_store.dart';
import 'data/store.dart';
import 'l10n/strings.dart';
import 'screens/splash_screen.dart';
import 'theme/palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppStore.instance = await _openStore();
  runApp(const KametiApp());
  _listenForInviteLinks();
  unawaited(Ads.init());
}

/// Firebase when the app was built with google-services.json, otherwise the
/// demo store with sample data.
Future<AppStore> _openStore() async {
  try {
    await Firebase.initializeApp();
    return FirebaseStore();
  } catch (e) {
    debugPrint('Firebase not configured, running in demo mode: $e');
    return MockStore();
  }
}

/// Opens invite links (https://<project>.web.app/join/<token>) tapped in
/// WhatsApp, SMS and so on.
void _listenForInviteLinks() {
  final store = AppStore.instance;
  if (store is! FirebaseStore) return;
  Future<void> open(Uri uri) async {
    if (!uri.path.startsWith('/join/')) return;
    if (!store.signedIn) {
      store.pendingInvite = FirebaseStore.tokenFrom(uri.toString());
      AppStore.showMessage('Log in to join the committee.');
      return;
    }
    try {
      final name = await store.joinWithLink(uri.toString());
      AppStore.showMessage('You joined {name}', {'name': name});
    } catch (e) {
      AppStore.reportError(e);
    }
  }

  final links = AppLinks();
  unawaited(links.getInitialLink().then((uri) {
    if (uri != null) open(uri);
  }));
  links.uriLinkStream.listen(open);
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
        scaffoldMessengerKey: AppStore.messenger,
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
