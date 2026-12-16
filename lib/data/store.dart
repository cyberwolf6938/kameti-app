import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/models.dart';

/// What the screens read and call. Two implementations:
/// - [FirebaseStore] (firebase_store.dart): the real backend.
/// - [MockStore] (mock_store.dart): sample data in memory, used when the app
///   is built without Firebase (no google-services.json), so the UI can still
///   be tried.
///
/// Changes are applied through the store and the UI rebuilds when it calls
/// [notifyListeners]. Firebase writes return futures; screens may ignore
/// them, errors are shown by [reportError].
abstract class AppStore extends ChangeNotifier {
  /// Set once in main() before the app starts.
  static late AppStore instance;

  /// Shows errors as a snackbar from anywhere.
  static final GlobalKey<ScaffoldMessengerState> messenger =
      GlobalKey<ScaffoldMessengerState>();

  /// Sample data, no backend.
  bool get isDemo;

  bool get signedIn;

  String get currentUserName;

  /// Email of the Google account (empty in demo mode).
  String get currentUserEmail;

  List<Committee> get committees;

  Committee? findById(String id) {
    for (final c in committees) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<ChatMessage> chatOf(String id);

  List<ActivityEntry> activityOf(String id);

  // ------------------------------------------------------------- Account

  Future<void> signInWithGoogle();

  Future<void> signOut();

  Future<void> deleteAccount();

  /// Link of the hosted privacy policy, or null in demo mode.
  Uri? get privacyPolicyUrl;

  // ------------------------------------------------------------ Payments

  Future<void> setPayment(String id, int member, int cycle, PayState state);

  Future<void> setPaidCount(String id, int member, int cycle, int count,
      {bool overdue = false});

  Future<void> setPayoutOrder(String id, List<int> order);

  // --------------------------------------------------------------- Draws

  /// One spin: returns the winner's member index, or -1.
  Future<int> spinNextCycle(String id);

  /// Every remaining position at once. False if it could not run.
  Future<bool> drawAll(String id);

  /// Marks me as watching (or no longer watching) a committee's live draw.
  void setWatching(String id, bool watching);

  // ---------------------------------------------------------------- Chat

  Future<void> sendMessage(String id, String text);

  // ----------------------------------------------------- Members, access

  /// Returns the link to send, or an empty string if the member has already
  /// joined (their access is then changed directly).
  Future<String> createInviteLink(String id, int member, Access access);

  Future<void> setAccess(String id, int member, Access access);

  /// Joins a committee from an invite link or code. Returns its name.
  Future<String> joinWithLink(String linkOrCode);

  Future<void> renameMember(String id, int member, String name);

  // ----------------------------------------------------------- Committee

  Future<Committee?> createCommittee({
    required String name,
    required int memberCount,
    required Frequency frequency,
    Frequency? payFrequency,
    required int amount,
    required DateTime startDate,
  });

  Future<void> renameCommittee(String id, String name);

  Future<void> setMembersCanChat(String id, bool value);

  Future<void> endCommittee(String id);

  Future<void> deleteCommittee(String id);

  // ------------------------------------------------------ App preferences

  AppLanguage language = AppLanguage.en;

  void setLanguage(AppLanguage l) {
    language = l;
    notifyListeners();
  }

  // Light by default, as in the design. Changed from Profile.
  ThemeMode themeMode = ThemeMode.light;

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    notifyListeners();
  }

  // -------------------------------------------------------------- Helpers

  /// Shows [message] (English, translated) at the bottom of the screen.
  static void showMessage(String message, [Map<String, Object?> args = const {}]) {
    messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr(message, args))));
  }

  /// Shows a failed action to the user. [error] may be a [StoreException]
  /// with an English message, or anything else.
  static void reportError(Object error) {
    debugPrint('Kameti error: $error');
    if (error is StoreException) {
      showMessage(error.message);
    } else {
      showMessage('Could not save. Check your internet and try again.');
    }
  }

  static const List<String> monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Label of cycle [i] for a committee starting on [start].
  static String cycleLabel(Frequency f, DateTime start, int i) {
    switch (f) {
      case Frequency.monthly:
        final d = DateTime(start.year, start.month + i, 1);
        return monthNames[d.month - 1];
      case Frequency.weekly:
        return 'W${i + 1}';
      case Frequency.daily:
        return 'D${i + 1}';
    }
  }

  /// e.g. "15 Dec 10:05".
  static String clock(DateTime t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '${t.day} ${monthNames[t.month - 1]} $hh:$mm';
  }
}

/// A failure with a message for the user (English, translated on screen).
class StoreException implements Exception {
  const StoreException(this.message);

  final String message;

  @override
  String toString() => message;
}
