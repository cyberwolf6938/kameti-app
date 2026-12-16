import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/models.dart';

/// In-memory store that drives the UI. Each method marks the spot where the
/// Firebase call goes (Auth, Firestore, Cloud Functions) once the backend exists.
class AppStore extends ChangeNotifier {
  AppStore._() {
    _seed();
    _seedPresence();
    // Members come and go now and then, so presence looks alive.
    Timer.periodic(const Duration(seconds: 20), (_) => _flipPresence());
  }

  // Presence is simulated. In production it comes from Firestore /
  // Realtime Database onDisconnect hooks.
  void _seedPresence() {
    for (final c in committees) {
      for (var i = 0; i < c.members.length; i++) {
        final m = c.members[i];
        m.online = m.name == currentUserName || (m.name.hashCode + i) % 3 != 0;
      }
    }
  }

  void _flipPresence() {
    if (committees.isEmpty) return;
    final c = committees[_rng.nextInt(committees.length)];
    final m = c.members[_rng.nextInt(c.members.length)];
    if (m.name == currentUserName) return;
    m.online = !m.online;
    notifyListeners();
  }

  static final AppStore instance = AppStore._();
  static final Random _rng = Random();

  static const List<String> _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  final String currentUserName = 'Tariq Mahmood';
  final String currentUserPhone = '+92 300 1234567';

  final List<Committee> committees = [];
  final Map<String, List<ChatMessage>> _chats = {};
  final Map<String, List<ActivityEntry>> _activity = {};

  Committee? findById(String id) {
    for (final c in committees) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<ChatMessage> chatOf(String id) => _chats.putIfAbsent(id, () => []);

  List<ActivityEntry> activityOf(String id) =>
      _activity.putIfAbsent(id, () => []);

  // ---------------------------------------------------------------- Payments

  void setPayment(String id, int member, int cycle, PayState state) {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended) return;
    c.payments[member][cycle] = state;
    if (state == PayState.paid) {
      c.paidCount[member][cycle] = c.installments;
    } else if (c.paidCount[member][cycle] >= c.installments) {
      c.paidCount[member][cycle] = 0;
    }
    _log(
      id,
      '{by} marked {name} · {label} as {state}',
      {'by': currentUserName, 'name': c.members[member].name, 'label': c.cycleLabels[cycle], '@state': state.name},
    );
    notifyListeners();
  }

  /// For committees paid several times per cycle (e.g. daily payments,
  /// monthly payout): records how many payments were made in a cycle.
  void setPaidCount(String id, int member, int cycle, int count,
      {bool overdue = false}) {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended) return;
    final n = c.installments;
    final k = count.clamp(0, n);
    c.paidCount[member][cycle] = k;
    final PayState state;
    if (k >= n) {
      state = PayState.paid;
    } else if (overdue) {
      state = PayState.overdue;
    } else if (cycle <= c.currentCycle) {
      state = PayState.pending;
    } else {
      state = PayState.upcoming;
    }
    c.payments[member][cycle] = state;
    _log(
      id,
      '{by} marked {name} · {label}: {k} of {n} paid',
      {'by': currentUserName, 'name': c.members[member].name, 'label': c.cycleLabels[cycle], 'k': k, 'n': n},
    );
    notifyListeners();
  }

  /// Admin sets the whole payout order by hand.
  void setPayoutOrder(String id, List<int> order) {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended) return;
    if (order.length != c.members.length ||
        order.toSet().length != order.length) {
      return;
    }
    c.payoutOrder
      ..clear()
      ..addAll(order);
    _log(id, 'Payout order changed by {by}', {'by': currentUserName});
    notifyListeners();
  }

  // ------------------------------------------------------------------- Draws

  /// Method A: one spin per cycle. The admin always takes the first cycle.
  /// Returns the winner's member index, or -1 if nothing is left to draw.
  int spinNextCycle(String id) {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.fullyDrawn) return -1;

    if (c.payoutOrder.isEmpty) {
      c.payoutOrder.add(0);
    } else {
      final taken = c.payoutOrder.toSet();
      final pool = [
        for (var i = 0; i < c.members.length; i++)
          if (!taken.contains(i)) i,
      ];
      c.payoutOrder.add(pool[_rng.nextInt(pool.length)]);
    }

    final winner = c.payoutOrder.last;
    final cycle = c.payoutOrder.length - 1;
    _log(
      id,
      'Spin: {name} receives {label} payout',
      {'name': c.members[winner].name, 'label': c.cycleLabels[cycle]},
    );
    notifyListeners();
    return winner;
  }

  /// Method B: every remaining position is drawn at once. The admin keeps
  /// cycle 1. Returns false if the draw was already done.
  bool drawAll(String id) {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.payoutOrder.length > 1) return false;

    final rest = [for (var i = 1; i < c.members.length; i++) i]..shuffle(_rng);
    c.payoutOrder
      ..clear()
      ..add(0)
      ..addAll(rest);
    _log(id, 'Full draw completed by {by}', {'by': currentUserName});
    notifyListeners();
    return true;
  }

  // -------------------------------------------------------------------- Chat

  void sendMessage(String id, String text) {
    final c = findById(id);
    if (c == null || c.ended || text.trim().isEmpty) return;
    if (!c.isAdmin && !c.membersCanChat) return;

    chatOf(id).add(
      ChatMessage(
        sender: currentUserName,
        text: text.trim(),
        time: _clock(),
        senderIsAdmin: c.isAdmin,
      ),
    );
    notifyListeners();
  }

  // ------------------------------------------------------- Members and access

  /// Creates a link for a member. A write link is meant to be single-use;
  /// the real enforcement (consuming the token) belongs to the backend.
  String createInviteLink(String id, int member, Access access) {
    final c = findById(id);
    if (c == null || !c.isAdmin) return '';

    c.members[member].access = access;
    final token = List.generate(10, (_) => _rng.nextInt(36).toRadixString(36))
        .join();
    _log(
      id,
      access == Access.write
          ? 'One-time write link created for {name}'
          : 'Read link created for {name}',
      {'name': c.members[member].name},
    );
    notifyListeners();
    return 'https://kameti.app/join/$token';
  }

  void setAccess(String id, int member, Access access) {
    final c = findById(id);
    if (c == null || !c.isAdmin) return;
    c.members[member].access = access;
    _log(id, '{name} access set to {access}', {'name': c.members[member].name, '@access': access == Access.write ? 'Write' : 'Read'});
    notifyListeners();
  }

  // ------------------------------------------------------------ Committee

  Committee createCommittee({
    required String name,
    required int memberCount,
    required Frequency frequency,
    Frequency? payFrequency,
    required int amount,
    required DateTime startDate,
  }) {
    final labels = [
      for (var i = 0; i < memberCount; i++)
        _cycleLabel(frequency, startDate, i),
    ];
    final names = [
      currentUserName,
      for (var i = 2; i <= memberCount; i++) 'Member $i',
    ];

    final c = _makeCommittee(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      amount: amount,
      frequency: frequency,
      payFrequency: payFrequency,
      cycleLabels: labels,
      memberNames: names,
      role: CommitteeRole.admin,
      currentCycle: 0,
      drawn: 1,
    );
    committees.insert(0, c);
    _log(c.id, 'Committee created by {by}', {'by': currentUserName});
    notifyListeners();
    return c;
  }

  void renameMember(String id, int member, String name) {
    final c = findById(id);
    final n = name.trim();
    if (c == null || !c.isAdmin || n.isEmpty) return;
    if (member < 0 || member >= c.members.length) return;
    final old = c.members[member].name;
    if (old == n) return;
    c.members[member].name = n;
    _log(id, '{old} renamed to {new}', {'old': old, 'new': n});
    notifyListeners();
  }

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

  void renameCommittee(String id, String name) {
    final c = findById(id);
    if (c == null || !c.isAdmin || name.trim().isEmpty) return;
    c.name = name.trim();
    _log(id, 'Committee renamed to {name}', {'name': c.name});
    notifyListeners();
  }

  void setMembersCanChat(String id, bool value) {
    final c = findById(id);
    if (c == null || !c.isAdmin) return;
    c.membersCanChat = value;
    _log(id, value ? 'Members can now send messages' : 'Chat set to admin-only');
    notifyListeners();
  }

  void endCommittee(String id) {
    final c = findById(id);
    if (c == null || !c.isAdmin) return;
    c.ended = true;
    _log(id, 'Committee ended by {by}', {'by': currentUserName});
    notifyListeners();
  }

  void deleteCommittee(String id) {
    committees.removeWhere((c) => c.id == id);
    _chats.remove(id);
    _activity.remove(id);
    notifyListeners();
  }

  void deleteAccount() {
    committees.clear();
    _chats.clear();
    _activity.clear();
    notifyListeners();
  }

  // -------------------------------------------------------------- Internals

  /// [text] is an English template; [args] fill its {placeholders}. An
  /// arg whose key starts with @ is itself translated. Translated on screen.
  void _log(String id, String text, [Map<String, Object> args = const {}]) {
    activityOf(id).insert(0, ActivityEntry(time: _clock(), text: text, args: args));
  }

  String _clock() {
    final t = DateTime.now();
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '${t.day} ${_monthNames[t.month - 1]} $hh:$mm';
  }

  String _cycleLabel(Frequency f, DateTime start, int i) {
    switch (f) {
      case Frequency.monthly:
        final d = DateTime(start.year, start.month + i, 1);
        return _monthNames[d.month - 1];
      case Frequency.weekly:
        return 'W${i + 1}';
      case Frequency.daily:
        return 'D${i + 1}';
    }
  }

  Committee _makeCommittee({
    required String id,
    required String name,
    required int amount,
    required Frequency frequency,
    Frequency? payFrequency,
    required List<String> cycleLabels,
    required List<String> memberNames,
    required CommitteeRole role,
    required int currentCycle,
    required int drawn,
  }) {
    final members = [
      for (var i = 0; i < memberNames.length; i++)
        Member(
          name: memberNames[i],
          isAdmin: i == 0,
          online: memberNames[i] == currentUserName || i % 3 != 0,
        ),
    ];

    PayState defaultState(int cycle) {
      if (cycle < currentCycle) return PayState.paid;
      if (cycle == currentCycle) return PayState.pending;
      return PayState.upcoming;
    }

    final payments = List.generate(
      memberNames.length,
      (_) => List.generate(cycleLabels.length, defaultState),
    );

    return Committee(
      id: id,
      name: name,
      amountPerMember: amount,
      frequency: frequency,
      payFrequency: payFrequency,
      cycleLabels: cycleLabels,
      members: members,
      myRole: role,
      payments: payments,
      payoutOrder: List.generate(drawn, (i) => i),
      currentCycle: currentCycle,
    );
  }

  void _seed() {
    final gulberg = _makeCommittee(
      id: 'gulberg',
      name: 'Gulberg Office Kameti',
      amount: 10000,
      frequency: Frequency.monthly,
      cycleLabels: const [
        'Oct', 'Nov', 'Dec', 'Jan', 'Feb', 'Mar',
        'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep',
      ],
      memberNames: const [
        'Tariq Mahmood', 'Ayesha Siddiqui', 'Usman Ghani', 'Bilal Ahmed',
        'Fatima Zahra', 'Hina Shah', 'Kamran Qureshi', 'Nadia Iqbal',
        'Ali Raza', 'Sana Malik', 'Zain Abbas', 'Amna Yousaf',
      ],
      role: CommitteeRole.admin,
      currentCycle: 3,
      drawn: 12,
    );
    gulberg.payments[0][3] = PayState.paid;
    gulberg.payments[3][3] = PayState.paid;
    gulberg.payments[2][2] = PayState.overdue;

    final siddiqui = _makeCommittee(
      id: 'siddiqui',
      name: 'Siddiqui Family',
      amount: 20000,
      frequency: Frequency.monthly,
      cycleLabels: const [
        'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
        'Jan', 'Feb', 'Mar', 'Apr', 'May',
      ],
      memberNames: const [
        'Imran Siddiqui', 'Tariq Mahmood', 'Rabia Siddiqui', 'Owais Khan',
        'Maryam Javed', 'Danish Ali', 'Saima Noor', 'Hamza Rauf',
        'Iqra Shabbir', 'Taha Sheikh',
      ],
      role: CommitteeRole.member,
      currentCycle: 6,
      drawn: 10,
    );

    final weekly = _makeCommittee(
      id: 'weekly',
      name: 'Office Friends Weekly',
      amount: 2000,
      frequency: Frequency.weekly,
      cycleLabels: const ['W1', 'W2', 'W3', 'W4', 'W5', 'W6', 'W7', 'W8'],
      memberNames: const [
        'Tariq Mahmood', 'Shoaib Akhtar', 'Komal Asif', 'Faisal Nawaz',
        'Hira Anwar', 'Adnan Latif', 'Mehak Riaz', 'Yasir Hameed',
      ],
      role: CommitteeRole.admin,
      currentCycle: 1,
      drawn: 2,
    );

    committees.addAll([gulberg, siddiqui, weekly]);

    _chats['gulberg'] = [
      const ChatMessage(
        sender: 'Tariq Mahmood',
        text:
            'Assalam-o-Alaikum everyone. Cycle 4 payout of Rs. 1,20,000 goes '
            'to Bilal Ahmed on 15 Jan. Please send your Rs. 10,000 before Friday.',
        time: '10:15',
        senderIsAdmin: true,
      ),
      const ChatMessage(
        sender: 'Bilal Ahmed',
        text:
            'JazakAllah Tariq bhai, I have already transferred my share via Raast.',
        time: '10:22',
      ),
      const ChatMessage(
        sender: 'Tariq Mahmood',
        text: 'جزاک اللہ، آپ کی ادائیگی شیٹ میں درج کر دی گئی ہے۔',
        time: '10:25',
        senderIsAdmin: true,
      ),
    ];

    _activity['gulberg'] = [
      const ActivityEntry(
        time: '15 Dec 10:05',
        text: '{by} marked {name} · {label} as {state}',
        args: {'by': 'Tariq Mahmood', 'name': 'Bilal Ahmed', 'label': 'Jan', '@state': 'paid'},
      ),
      const ActivityEntry(
        time: '14 Dec 18:40',
        text: '{name} · {label} marked {state}',
        args: {'name': 'Usman Ghani', 'label': 'Dec', '@state': 'overdue'},
      ),
      const ActivityEntry(
        time: '01 Dec 09:00',
        text: 'Committee created by {by}',
        args: {'by': 'Tariq Mahmood'},
      ),
    ];
  }
}
