import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart' hide Query;
import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/models.dart';
import 'store.dart';

/// The real backend, on the Firebase free (Spark) plan:
/// - Firebase Auth with Google sign-in.
/// - Firestore for committees, payments, chat, activity and invites. The
///   security rules (firestore.rules) decide who may change what.
/// - Realtime Database for who is online and who is watching a live draw.
///
/// Firestore layout:
///   users/{uid}                    name, email
///   committees/{id}                the committee; see [_toCommittee]
///   committees/{id}/messages/{m}   chat
///   committees/{id}/activity/{a}   activity log
///   invites/{token}                invite links
/// Realtime Database:
///   status/{uid}                   {online, at}
///   watching/{committeeId}/{uid}   true while on the live draw screen
class FirebaseStore extends AppStore {
  FirebaseStore() {
    _auth.authStateChanges().listen(_onUser);
    _lifecycle = AppLifecycleListener(
      onShow: () => _db.goOnline(),
      onHide: () => _db.goOffline(),
    );
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _fs = FirebaseFirestore.instance;
  final FirebaseDatabase _db = FirebaseDatabase.instance;
  static final Random _rng = Random.secure();

  // ignore: unused_field
  late final AppLifecycleListener _lifecycle;

  bool _googleReady = false;

  User? get _user => _auth.currentUser;
  String get _uid => _user!.uid;

  String _name = '';

  /// Raw committee documents by id, newest first.
  final Map<String, Map<String, dynamic>> _raw = {};
  List<Committee> _committees = [];

  final Map<String, List<ChatMessage>> _chats = {};
  final Map<String, List<ActivityEntry>> _activity = {};

  final Set<String> _online = {};
  final Map<String, Set<String>> _watching = {};

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _committeesSub;
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _chatSubs = {};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _activitySubs = {};
  final Map<String, StreamSubscription<DatabaseEvent>> _statusSubs = {};
  final Map<String, StreamSubscription<DatabaseEvent>> _watchSubs = {};
  StreamSubscription<DatabaseEvent>? _connectedSub;

  /// An invite opened before signing in; used right after sign-in.
  String? pendingInvite;

  @override
  bool get isDemo => false;

  @override
  bool get signedIn => _user != null;

  @override
  String get currentUserName =>
      _name.isNotEmpty ? _name : (_user?.displayName ?? '');

  @override
  String get currentUserEmail => _user?.email ?? '';

  @override
  List<Committee> get committees => _committees;

  String get _projectId => Firebase.app().options.projectId;

  /// Invite links and web pages are served by Firebase Hosting (free).
  String get _site => 'https://$_projectId.web.app';

  @override
  Uri? get privacyPolicyUrl => Uri.parse('$_site/privacy');

  CollectionReference<Map<String, dynamic>> get _committeesRef =>
      _fs.collection('committees');

  DocumentReference<Map<String, dynamic>> _doc(String id) =>
      _committeesRef.doc(id);

  // =============================================================== Account

  @override
  Future<void> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize();
      _googleReady = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const StoreException('Sign-in cancelled');
      }
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const StoreException('Google sign-in failed. Try again.');
    }
    await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
  }

  Future<void> _onUser(User? user) async {
    await _stopListening();
    _raw.clear();
    _committees = [];
    _chats.clear();
    _activity.clear();
    _online.clear();
    _watching.clear();
    _name = '';
    if (user == null) {
      notifyListeners();
      return;
    }

    _name = user.displayName ?? '';
    notifyListeners();
    unawaited(_saveProfile(user));
    _startPresence(user.uid);

    _committeesSub = _committeesRef
        .where('memberUids', arrayContains: user.uid)
        .snapshots()
        .listen(_onCommittees, onError: AppStore.reportError);

    final invite = pendingInvite;
    if (invite != null) {
      pendingInvite = null;
      try {
        final name = await joinWithLink(invite);
        AppStore.showMessage('You joined {name}', {'name': name});
      } catch (e) {
        AppStore.reportError(e);
      }
    }
  }

  Future<void> _saveProfile(User user) async {
    final ref = _fs.collection('users').doc(user.uid);
    try {
      final snap = await ref.get();
      final saved = snap.data()?['name'];
      if (saved is String && saved.isNotEmpty) {
        _name = saved;
        notifyListeners();
        return;
      }
      await ref.set({
        'name': (user.displayName ?? '').trim().isEmpty
            ? (user.email ?? 'Member').split('@').first
            : user.displayName!.trim(),
        'email': user.email ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Profile not saved: $e');
    }
  }

  Future<void> _stopListening() async {
    await _committeesSub?.cancel();
    _committeesSub = null;
    await _connectedSub?.cancel();
    _connectedSub = null;
    for (final s in [
      ..._chatSubs.values,
      ..._activitySubs.values,
      ..._statusSubs.values,
      ..._watchSubs.values,
    ]) {
      await s.cancel();
    }
    _chatSubs.clear();
    _activitySubs.clear();
    _statusSubs.clear();
    _watchSubs.clear();
  }

  @override
  Future<void> signOut() async {
    final uid = _user?.uid;
    if (uid != null) {
      try {
        await _db.ref('status/$uid').set({'online': false, 'at': ServerValue.timestamp});
      } catch (_) {}
    }
    await _auth.signOut();
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }

  /// Removes everything of mine, then the account itself:
  /// - committees I admin, with their chat, activity and invites;
  /// - my slot link and chat messages in committees I am a member of;
  /// - my profile and presence.
  @override
  Future<void> deleteAccount() async {
    final user = _user;
    if (user == null) return;
    final uid = user.uid;

    for (final entry in [..._raw.entries]) {
      final id = entry.key;
      final data = entry.value;
      if (data['adminUid'] == uid) {
        await _deleteCommitteeData(id);
      } else {
        await _deleteWhere(_doc(id).collection('messages').where('senderUid', isEqualTo: uid));
        final links = Map<String, dynamic>.from(data['links'] as Map? ?? {});
        final slot = links.entries
            .firstWhere((e) => e.value == uid, orElse: () => const MapEntry('', null))
            .key;
        if (slot.isNotEmpty) {
          await _doc(id).update({
            'links.$slot': FieldValue.delete(),
            'memberUids': FieldValue.arrayRemove([uid]),
            'writers': FieldValue.arrayRemove([uid]),
            'leaveSlot': slot,
          });
        }
      }
    }
    await _deleteWhere(_fs.collection('invites').where('createdBy', isEqualTo: uid));
    await _fs.collection('users').doc(uid).delete();
    await _db.ref('status/$uid').remove();

    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      // Firebase asks for a fresh sign-in before deleting an account.
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      await user.reauthenticateWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      await user.delete();
    }
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
  }

  Future<void> _deleteWhere(Query<Map<String, dynamic>> query) async {
    while (true) {
      final snap = await query.limit(400).get();
      if (snap.docs.isEmpty) return;
      final batch = _fs.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
      if (snap.docs.length < 400) return;
    }
  }

  Future<void> _deleteCommitteeData(String id) async {
    await _deleteWhere(_doc(id).collection('messages'));
    await _deleteWhere(_doc(id).collection('activity'));
    await _deleteWhere(_fs
        .collection('invites')
        .where('createdBy', isEqualTo: _uid)
        .where('committeeId', isEqualTo: id));
    await _doc(id).delete();
  }

  // ============================================================== Presence

  void _startPresence(String uid) {
    final me = _db.ref('status/$uid');
    _connectedSub = _db.ref('.info/connected').onValue.listen((event) async {
      if (event.snapshot.value != true) return;
      await me.onDisconnect().set({'online': false, 'at': ServerValue.timestamp});
      await me.set({'online': true, 'at': ServerValue.timestamp});
    });
  }

  /// Follows the online status of everyone linked in my committees.
  void _followStatus(Iterable<String> uids) {
    final wanted = uids.toSet();
    for (final uid in [..._statusSubs.keys]) {
      if (!wanted.contains(uid)) {
        _statusSubs.remove(uid)?.cancel();
        _online.remove(uid);
      }
    }
    for (final uid in wanted) {
      _statusSubs.putIfAbsent(uid, () {
        return _db.ref('status/$uid/online').onValue.listen((e) {
          final on = e.snapshot.value == true;
          if (on == _online.contains(uid)) return;
          on ? _online.add(uid) : _online.remove(uid);
          _rebuild();
        });
      });
    }
  }

  @override
  void setWatching(String id, bool watching) {
    final user = _user;
    if (user == null) return;
    final me = _db.ref('watching/$id/${user.uid}');
    if (watching) {
      me.onDisconnect().remove();
      me.set(true);
      _watchSubs.putIfAbsent(id, () {
        return _db.ref('watching/$id').onValue.listen((e) {
          final v = e.snapshot.value;
          _watching[id] = v is Map ? v.keys.map((k) => '$k').toSet() : <String>{};
          _rebuild();
        });
      });
    } else {
      me.remove();
      me.onDisconnect().cancel();
      _watchSubs.remove(id)?.cancel();
      _watching.remove(id);
      // Called from a screen's dispose, when the widget tree is locked.
      Future.microtask(_rebuild);
    }
  }

  // ======================================================= Reading committees

  void _onCommittees(QuerySnapshot<Map<String, dynamic>> snap) {
    _raw.clear();
    for (final d in snap.docs) {
      _raw[d.id] = d.data();
    }
    final ids = _raw.keys.toSet();
    for (final id in [..._chatSubs.keys]) {
      if (!ids.contains(id)) _chatSubs.remove(id)?.cancel();
    }
    for (final id in [..._activitySubs.keys]) {
      if (!ids.contains(id)) _activitySubs.remove(id)?.cancel();
    }
    _followStatus({
      for (final data in _raw.values)
        for (final v in (data['links'] as Map? ?? {}).values)
          if (v is String && v != _user?.uid) v,
    });
    _rebuild();
  }

  void _rebuild() {
    final list = [
      for (final e in _raw.entries) _toCommittee(e.key, e.value),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _committees = [for (final c in list) c.committee];
    notifyListeners();
  }

  /// Committee document fields:
  ///   name, amount, frequency, payFrequency ('daily'|'weekly'|'monthly'),
  ///   cycleLabels [String], startDate, createdAt,
  ///   adminUid, memberUids [uid], links {slot: uid}, writers [uid],
  ///   members [{name, isAdmin, access}], slots [0..n-1],
  ///   cells {'member_cycle': {s: PayState name, k: payments made}},
  ///   payoutOrder [slot], lastDraw {seq, kind, start, at},
  ///   membersCanChat, ended.
  _Sorted _toCommittee(String id, Map<String, dynamic> d) {
    final uid = _user?.uid;
    final links = <int, String>{
      for (final e in (d['links'] as Map? ?? {}).entries)
        if (int.tryParse('${e.key}') != null && e.value is String)
          int.parse('${e.key}'): e.value as String,
    };
    final writers = {for (final w in (d['writers'] as List? ?? [])) '$w'};
    final watching = _watching[id] ?? const <String>{};
    final rawMembers = (d['members'] as List? ?? []).cast<Map>();

    final members = <Member>[
      for (var i = 0; i < rawMembers.length; i++)
        Member(
          name: '${rawMembers[i]['name'] ?? 'Member ${i + 1}'}',
          isAdmin: rawMembers[i]['isAdmin'] == true,
          uid: links[i],
          access: links[i] != null
              ? (writers.contains(links[i]) ? Access.write : Access.read)
              : (rawMembers[i]['access'] == 'write' ? Access.write : Access.read),
          online: links[i] != null && (links[i] == uid || _online.contains(links[i])),
          watching: links[i] != null && watching.contains(links[i]),
        ),
    ];

    final labels = [for (final l in (d['cycleLabels'] as List? ?? [])) '$l'];
    final frequency = _frequency(d['frequency']);
    final payFrequency = _frequency(d['payFrequency'] ?? d['frequency']);
    final start = (d['startDate'] as Timestamp?)?.toDate() ?? DateTime.now();
    final current = _currentCycle(frequency, start, labels.length);
    final n = members.length;

    final cells = Map<String, dynamic>.from(d['cells'] as Map? ?? {});
    final payments = [
      for (var m = 0; m < n; m++)
        [
          for (var k = 0; k < labels.length; k++)
            _state(cells['${m}_$k'], k <= current ? PayState.pending : PayState.upcoming),
        ],
    ];

    final order = [
      for (final v in (d['payoutOrder'] as List? ?? []))
        if (v is int && v >= 0 && v < n) v,
    ];
    final lastDraw = d['lastDraw'] as Map?;
    final myIndex = links.entries
        .firstWhere((e) => e.value == uid, orElse: () => const MapEntry(-1, ''))
        .key;

    final c = Committee(
      id: id,
      name: '${d['name'] ?? ''}',
      amountPerMember: (d['amount'] as num?)?.toInt() ?? 0,
      frequency: frequency,
      payFrequency: payFrequency,
      cycleLabels: labels,
      members: members,
      myRole: d['adminUid'] == uid ? CommitteeRole.admin : CommitteeRole.member,
      payments: payments,
      payoutOrder: order,
      currentCycle: current,
      membersCanChat: d['membersCanChat'] == true,
      ended: d['ended'] == true,
      myIndex: myIndex,
      myCanWrite: uid != null && writers.contains(uid),
      lastDrawSeq: (lastDraw?['seq'] as num?)?.toInt() ?? 0,
      lastDrawKind: lastDraw?['kind'] as String?,
      lastDrawStart: (lastDraw?['start'] as num?)?.toInt() ?? 0,
    );
    // Partial payments (e.g. 12 of 30 daily payments this month).
    for (var m = 0; m < n; m++) {
      for (var k = 0; k < labels.length; k++) {
        final cell = cells['${m}_$k'];
        if (cell is Map && cell['k'] is num) {
          c.paidCount[m][k] = (cell['k'] as num).toInt().clamp(0, c.installments);
        }
      }
    }
    final created = (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    return _Sorted(c, created);
  }

  static Frequency _frequency(Object? v) => Frequency.values.firstWhere(
        (f) => f.name == v,
        orElse: () => Frequency.monthly,
      );

  static PayState _state(Object? cell, PayState fallback) {
    if (cell is! Map) return fallback;
    return PayState.values.firstWhere(
      (s) => s.name == cell['s'],
      orElse: () => fallback,
    );
  }

  /// The cycle running today, from the start date.
  static int _currentCycle(Frequency f, DateTime start, int cycles) {
    final now = DateTime.now();
    final int i;
    switch (f) {
      case Frequency.monthly:
        var months = (now.year - start.year) * 12 + now.month - start.month;
        if (now.day < start.day) months--;
        i = months;
      case Frequency.weekly:
        i = now.difference(start).inDays ~/ 7;
      case Frequency.daily:
        i = now.difference(start).inDays;
    }
    if (cycles == 0) return 0;
    return i.clamp(0, cycles - 1);
  }

  // ============================================================ Chat, log

  @override
  List<ChatMessage> chatOf(String id) {
    _chatSubs.putIfAbsent(id, () {
      return _doc(id)
          .collection('messages')
          .orderBy('at', descending: true)
          .limit(300)
          .snapshots()
          .listen((snap) {
        final uid = _user?.uid;
        _chats[id] = [
          for (final d in snap.docs.reversed)
            ChatMessage(
              sender: '${d.data()['senderName'] ?? ''}',
              text: '${d.data()['text'] ?? ''}',
              time: _time(d.data()['at']),
              senderIsAdmin: d.data()['senderIsAdmin'] == true,
              mine: d.data()['senderUid'] == uid,
            ),
        ];
        notifyListeners();
      }, onError: AppStore.reportError);
    });
    return _chats[id] ?? const [];
  }

  @override
  List<ActivityEntry> activityOf(String id) {
    _activitySubs.putIfAbsent(id, () {
      return _doc(id)
          .collection('activity')
          .orderBy('at', descending: true)
          .limit(200)
          .snapshots()
          .listen((snap) {
        _activity[id] = [
          for (final d in snap.docs)
            ActivityEntry(
              time: _time(d.data()['at']),
              text: '${d.data()['text'] ?? ''}',
              args: {
                for (final e in (d.data()['args'] as Map? ?? {}).entries)
                  '${e.key}': (e.value ?? '') as Object,
              },
            ),
        ];
        notifyListeners();
      }, onError: AppStore.reportError);
    });
    return _activity[id] ?? const [];
  }

  static String _time(Object? at) =>
      AppStore.clock(at is Timestamp ? at.toDate() : DateTime.now());

  void _log(WriteBatch batch, String id, String text,
      [Map<String, Object> args = const {}]) {
    batch.set(_doc(id).collection('activity').doc(), {
      'text': text,
      'args': args,
      'at': FieldValue.serverTimestamp(),
      'byUid': _uid,
    });
  }

  @override
  Future<void> sendMessage(String id, String text) async {
    final c = findById(id);
    final t = text.trim();
    if (c == null || c.ended || t.isEmpty) return;
    if (!c.isAdmin && !c.membersCanChat) return;
    await _guard(() => _doc(id).collection('messages').add({
          'senderUid': _uid,
          'senderName': currentUserName,
          'senderIsAdmin': c.isAdmin,
          'text': t.length > 2000 ? t.substring(0, 2000) : t,
          'at': FieldValue.serverTimestamp(),
        }));
  }

  /// Runs a write and shows any failure instead of throwing.
  Future<T?> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (e) {
      AppStore.reportError(e);
      return null;
    }
  }

  // ============================================================== Payments

  /// Payments are edited by the admin, or once by a member holding a
  /// one-time write (who loses it with this write).
  Future<void> _writeCell(Committee c, int member, int cycle, PayState state,
      int count, String text, Map<String, Object> args) async {
    if (!c.canEditSheet) return;
    final batch = _fs.batch();
    final update = <String, Object>{
      'cells.${member}_$cycle': {'s': state.name, 'k': count},
    };
    if (!c.isAdmin) update['writers'] = FieldValue.arrayRemove([_uid]);
    _log(batch, c.id, text, args);
    batch.update(_doc(c.id), update);
    await _guard(batch.commit);
  }

  @override
  Future<void> setPayment(String id, int member, int cycle, PayState state) async {
    final c = findById(id);
    if (c == null) return;
    final k = state == PayState.paid
        ? c.installments
        : (c.paidCount[member][cycle] >= c.installments ? 0 : c.paidCount[member][cycle]);
    await _writeCell(c, member, cycle, state, k, '{by} marked {name} · {label} as {state}', {
      'by': currentUserName,
      'name': c.members[member].name,
      'label': c.cycleLabels[cycle],
      '@state': state.name,
    });
  }

  @override
  Future<void> setPaidCount(String id, int member, int cycle, int count,
      {bool overdue = false}) async {
    final c = findById(id);
    if (c == null) return;
    final n = c.installments;
    final k = count.clamp(0, n);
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
    await _writeCell(c, member, cycle, state, k, '{by} marked {name} · {label}: {k} of {n} paid', {
      'by': currentUserName,
      'name': c.members[member].name,
      'label': c.cycleLabels[cycle],
      'k': k,
      'n': n,
    });
  }

  @override
  Future<void> setPayoutOrder(String id, List<int> order) async {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended) return;
    if (order.length != c.members.length || order.toSet().length != order.length) return;
    final batch = _fs.batch();
    batch.update(_doc(id), {'payoutOrder': order});
    _log(batch, id, 'Payout order changed by {by}', {'by': currentUserName});
    await _guard(batch.commit);
  }

  // ================================================================= Draws

  /// The draw runs on the admin's phone with a secure random generator, in
  /// a transaction so two taps can't draw twice. The rules only accept one
  /// new position added to the order (or a full order).
  @override
  Future<int> spinNextCycle(String id) async {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended || c.fullyDrawn) return -1;
    try {
      return await _fs.runTransaction<int>((tx) async {
        final snap = await tx.get(_doc(id));
        final d = snap.data();
        if (d == null) return -1;
        final order = [for (final v in (d['payoutOrder'] as List? ?? [])) v as int];
        final n = (d['members'] as List).length;
        if (order.length >= n) return -1;
        final taken = order.toSet();
        final pool = [for (var i = 0; i < n; i++) if (!taken.contains(i)) i];
        // The admin (slot 0) always takes the first payout.
        final winner = order.isEmpty && pool.contains(0) ? 0 : pool[_rng.nextInt(pool.length)];
        final cycle = order.length;
        final seq = ((d['lastDraw'] as Map?)?['seq'] as num?)?.toInt() ?? 0;
        tx.update(_doc(id), {
          'payoutOrder': [...order, winner],
          'lastDraw': {
            'seq': seq + 1,
            'kind': 'spin',
            'start': cycle,
            'at': FieldValue.serverTimestamp(),
          },
        });
        tx.set(_doc(id).collection('activity').doc(), {
          'text': 'Spin: {name} receives {label} payout',
          'args': {
            'name': '${(d['members'] as List)[winner]['name']}',
            'label': '${(d['cycleLabels'] as List)[cycle]}',
          },
          'at': FieldValue.serverTimestamp(),
          'byUid': _uid,
        });
        return winner;
      });
    } catch (e) {
      AppStore.reportError(e);
      return -1;
    }
  }

  @override
  Future<bool> drawAll(String id) async {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended || c.payoutOrder.length > 1) return false;
    try {
      return await _fs.runTransaction<bool>((tx) async {
        final snap = await tx.get(_doc(id));
        final d = snap.data();
        if (d == null) return false;
        final order = [for (final v in (d['payoutOrder'] as List? ?? [])) v as int];
        if (order.length > 1) return false;
        final n = (d['members'] as List).length;
        final rest = [for (var i = 1; i < n; i++) i]..shuffle(_rng);
        final seq = ((d['lastDraw'] as Map?)?['seq'] as num?)?.toInt() ?? 0;
        tx.update(_doc(id), {
          'payoutOrder': [0, ...rest],
          'lastDraw': {
            'seq': seq + 1,
            'kind': 'all',
            'start': order.isEmpty ? 0 : 1,
            'at': FieldValue.serverTimestamp(),
          },
        });
        tx.set(_doc(id).collection('activity').doc(), {
          'text': 'Full draw completed by {by}',
          'args': {'by': currentUserName},
          'at': FieldValue.serverTimestamp(),
          'byUid': _uid,
        });
        return true;
      });
    } catch (e) {
      AppStore.reportError(e);
      return false;
    }
  }

  // ======================================================= Members, access

  static String _newToken() {
    final bytes = List<int>.generate(18, (_) => _rng.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  @override
  Future<String> createInviteLink(String id, int member, Access access) async {
    final c = findById(id);
    if (c == null || !c.isAdmin || member < 0 || member >= c.members.length) return '';
    final m = c.members[member];
    if (m.uid != null) {
      // Already joined: change their access directly.
      await setAccess(id, member, access);
      return '';
    }
    final token = _newToken();
    final batch = _fs.batch();
    batch.set(_fs.collection('invites').doc(token), {
      'committeeId': id,
      'member': member,
      'access': access.name,
      'createdBy': _uid,
      'createdAt': FieldValue.serverTimestamp(),
      'used': false,
    });
    batch.update(_doc(id), {'members': _membersWith(id, member, access: access)});
    _log(
      batch,
      id,
      access == Access.write
          ? 'One-time write link created for {name}'
          : 'Read link created for {name}',
      {'name': m.name},
    );
    await batch.commit();
    return '$_site/join/$token';
  }

  /// The raw members list with one entry changed.
  List<Map<String, dynamic>> _membersWith(String id, int member,
      {Access? access, String? name}) {
    final raw = [
      for (final m in (_raw[id]?['members'] as List? ?? []))
        Map<String, dynamic>.from(m as Map),
    ];
    if (access != null) raw[member]['access'] = access.name;
    if (name != null) raw[member]['name'] = name;
    return raw;
  }

  @override
  Future<void> setAccess(String id, int member, Access access) async {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended) return;
    final m = c.members[member];
    final batch = _fs.batch();
    final update = <String, Object>{
      'members': _membersWith(id, member, access: access),
    };
    if (m.uid != null) {
      update['writers'] = access == Access.write
          ? FieldValue.arrayUnion([m.uid])
          : FieldValue.arrayRemove([m.uid]);
    }
    batch.update(_doc(id), update);
    _log(batch, id, '{name} access set to {access}', {
      'name': m.name,
      '@access': access == Access.write ? 'Write' : 'Read',
    });
    await _guard(batch.commit);
  }

  /// Accepts "https://<project>.web.app/join/<token>" or the bare token.
  static String? tokenFrom(String linkOrCode) {
    final text = linkOrCode.trim();
    final match = RegExp(r'([A-Za-z0-9_-]{20,})/?$').firstMatch(text);
    return match?.group(1);
  }

  @override
  Future<String> joinWithLink(String linkOrCode) async {
    final token = tokenFrom(linkOrCode);
    if (token == null) throw const StoreException('This invite link is not valid.');
    if (_user == null) {
      pendingInvite = token;
      throw const StoreException('Log in first, then the invite opens.');
    }
    final inviteRef = _fs.collection('invites').doc(token);
    final invite = (await inviteRef.get()).data();
    if (invite == null) throw const StoreException('This invite link is not valid.');
    final id = '${invite['committeeId']}';
    if (_raw.containsKey(id)) return '${_raw[id]?['name'] ?? ''}';
    if (invite['used'] == true) {
      throw const StoreException('This invite link was already used. Ask the admin for a new one.');
    }
    final slot = '${invite['member']}';
    final batch = _fs.batch();
    batch.update(_doc(id), {
      'links.$slot': _uid,
      'memberUids': FieldValue.arrayUnion([_uid]),
      if (invite['access'] == 'write') 'writers': FieldValue.arrayUnion([_uid]),
      'joinToken': token,
    });
    batch.update(inviteRef, {
      'used': true,
      'usedBy': _uid,
      'usedAt': FieldValue.serverTimestamp(),
    });
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const StoreException('This invite link is not valid any more. Ask the admin for a new one.');
      }
      rethrow;
    }
    final joined = await _doc(id).get();
    return '${joined.data()?['name'] ?? ''}';
  }

  @override
  Future<void> renameMember(String id, int member, String name) async {
    final c = findById(id);
    final n = name.trim();
    if (c == null || !c.isAdmin || c.ended || n.isEmpty) return;
    if (member < 0 || member >= c.members.length) return;
    final old = c.members[member].name;
    if (old == n) return;
    final batch = _fs.batch();
    batch.update(_doc(id), {'members': _membersWith(id, member, name: n)});
    _log(batch, id, '{old} renamed to {new}', {'old': old, 'new': n});
    await _guard(batch.commit);
  }

  // ============================================================= Committee

  @override
  Future<Committee?> createCommittee({
    required String name,
    required int memberCount,
    required Frequency frequency,
    Frequency? payFrequency,
    required int amount,
    required DateTime startDate,
  }) async {
    if (_user == null) return null;
    final ref = _committeesRef.doc();
    final batch = _fs.batch();
    batch.set(ref, {
      'name': name.trim(),
      'amount': amount,
      'frequency': frequency.name,
      'payFrequency': (payFrequency ?? frequency).name,
      'cycleLabels': [
        for (var i = 0; i < memberCount; i++) AppStore.cycleLabel(frequency, startDate, i),
      ],
      'startDate': Timestamp.fromDate(DateTime(startDate.year, startDate.month, startDate.day)),
      'createdAt': FieldValue.serverTimestamp(),
      'adminUid': _uid,
      'memberUids': [_uid],
      'links': {'0': _uid},
      'writers': <String>[],
      'members': [
        {'name': currentUserName, 'isAdmin': true, 'access': 'write'},
        for (var i = 2; i <= memberCount; i++)
          {'name': 'Member $i', 'isAdmin': false, 'access': 'read'},
      ],
      'slots': [for (var i = 0; i < memberCount; i++) i],
      'cells': <String, Object>{},
      // The admin takes the first payout, as in the draw.
      'payoutOrder': [0],
      'membersCanChat': false,
      'ended': false,
    });
    _log(batch, ref.id, 'Committee created by {by}', {'by': currentUserName});
    // Not awaited past the local write: works offline, syncs later.
    unawaited(_guard(batch.commit));
    return null;
  }

  @override
  Future<void> renameCommittee(String id, String name) async {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended || name.trim().isEmpty) return;
    final batch = _fs.batch();
    batch.update(_doc(id), {'name': name.trim()});
    _log(batch, id, 'Committee renamed to {name}', {'name': name.trim()});
    await _guard(batch.commit);
  }

  @override
  Future<void> setMembersCanChat(String id, bool value) async {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended) return;
    final batch = _fs.batch();
    batch.update(_doc(id), {'membersCanChat': value});
    _log(batch, id, value ? 'Members can now send messages' : 'Chat set to admin-only');
    await _guard(batch.commit);
  }

  @override
  Future<void> endCommittee(String id) async {
    final c = findById(id);
    if (c == null || !c.isAdmin || c.ended) return;
    final batch = _fs.batch();
    batch.update(_doc(id), {'ended': true});
    _log(batch, id, 'Committee ended by {by}', {'by': currentUserName});
    await _guard(batch.commit);
  }

  @override
  Future<void> deleteCommittee(String id) async {
    final c = findById(id);
    if (c == null || !c.isAdmin) return;
    await _guard(() => _deleteCommitteeData(id));
  }
}

class _Sorted {
  _Sorted(this.committee, this.createdAt);

  final Committee committee;
  final DateTime createdAt;
}
