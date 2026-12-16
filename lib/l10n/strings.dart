import 'package:flutter/widgets.dart';

import '../data/store.dart';
import 'ur.dart';

enum AppLanguage { en, ur }

/// Translates an English UI string. `{name}` placeholders are filled from
/// [args]. Unknown strings fall back to English.
String tr(String en, [Map<String, Object?> args = const {}]) {
  var s = AppStore.instance.language == AppLanguage.ur ? (urdu[en] ?? en) : en;
  args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

/// Rebuilds every widget so a language change shows at once.
void rebuildAllWidgets(BuildContext context) {
  void walk(Element e) {
    e.markNeedsBuild();
    e.visitChildren(walk);
  }

  (context as Element).visitChildren(walk);
  WidgetsBinding.instance.rootElement?.visitChildren(walk);
}
