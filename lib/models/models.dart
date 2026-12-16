import '../l10n/strings.dart';

enum Frequency { daily, weekly, monthly }

extension FrequencyLabel on Frequency {
  String get label => switch (this) {
        Frequency.daily => tr('Daily'),
        Frequency.weekly => tr('Weekly'),
        Frequency.monthly => tr('Monthly'),
      };

  /// How many payments of this frequency fall in one payout cycle of [payout].
  /// A month is counted as 30 days and 4 weeks.
  int perCycle(Frequency payout) => switch ((this, payout)) {
        (Frequency.daily, Frequency.weekly) => 7,
        (Frequency.daily, Frequency.monthly) => 30,
        (Frequency.weekly, Frequency.monthly) => 4,
        _ => 1,
      };

}

enum PayState { paid, pending, overdue, upcoming }

extension PayStateLabel on PayState {
  String get label => switch (this) {
        PayState.paid => tr('Paid'),
        PayState.pending => tr('Pending'),
        PayState.overdue => tr('Overdue'),
        PayState.upcoming => tr('Upcoming'),
      };
}

/// Read: member can view the whole sheet. Write: one-time edit permission.
enum Access { read, write }

enum CommitteeRole { admin, member }

class Member {
  Member({
    required this.name,
    this.isAdmin = false,
    this.access = Access.read,
    this.online = false,
  });

  /// Simulated until the backend tracks presence.
  bool online;

  String name;
  final bool isAdmin;
  Access access;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class Committee {
  Committee({
    required this.id,
    required this.name,
    required this.amountPerMember,
    required this.frequency,
    Frequency? payFrequency,
    required this.cycleLabels,
    required this.members,
    required this.myRole,
    required this.payments,
    required this.payoutOrder,
    this.currentCycle = 0,
    this.membersCanChat = false,
    this.ended = false,
  })  : payFrequency = payFrequency ?? frequency,
        paidCount = [
          for (final row in payments)
            [for (final s in row) s == PayState.paid ? 1 : 0],
        ] {
    final n = installments;
    for (var m = 0; m < paidCount.length; m++) {
      for (var k = 0; k < paidCount[m].length; k++) {
        paidCount[m][k] *= n;
      }
    }
  }

  final String id;
  String name;
  /// Amount of one payment (daily, weekly or monthly, see [payFrequency]).
  final int amountPerMember;

  /// How often the committee opens: one payout per cycle.
  final Frequency frequency;

  /// How often members pay. Never slower than [frequency].
  final Frequency payFrequency;

  /// paidCount[member][cycle] = payments made in that cycle, out of
  /// [installments].
  final List<List<int>> paidCount;
  final List<String> cycleLabels;
  final List<Member> members;
  final CommitteeRole myRole;

  /// payments[member][cycle]
  final List<List<PayState>> payments;

  /// payoutOrder[cycle] = member index who receives that cycle's pot.
  /// Only the cycles drawn so far are present.
  ///
  /// The admin can reorder it by hand, which fills in every position.
  final List<int> payoutOrder;

  int currentCycle;
  bool membersCanChat;
  bool ended;

  bool get isAdmin => myRole == CommitteeRole.admin;
  int get installments => payFrequency.perCycle(frequency);
  int get perMemberPerCycle => amountPerMember * installments;
  int get pot => perMemberPerCycle * members.length;

  /// e.g. "Daily · opens monthly".
  String get scheduleLabel => payFrequency == frequency
      ? frequency.label
      : tr('{pay} · opens {payout}', {'pay': payFrequency.label, 'payout': frequency.label});

  /// Members in payout order: drawn positions first, the rest after.
  List<int> get rowOrder {
    final seen = payoutOrder.toSet();
    return [
      ...payoutOrder,
      for (var i = 0; i < members.length; i++)
        if (!seen.contains(i)) i,
    ];
  }
  int get cycles => cycleLabels.length;
  bool get fullyDrawn => payoutOrder.length >= members.length;

  int? winnerOf(int cycle) {
    return cycle < payoutOrder.length ? payoutOrder[cycle] : null;
  }
}

class ChatMessage {
  const ChatMessage({
    required this.sender,
    required this.text,
    required this.time,
    this.senderIsAdmin = false,
  });

  final String sender;
  final String text;
  final String time;
  final bool senderIsAdmin;
}

class ActivityEntry {
  const ActivityEntry({required this.time, required this.text, this.args = const {}});

  final String time;

  /// English template, translated with [args] when shown.
  final String text;
  final Map<String, Object> args;

  String get display => tr(text, {
        for (final e in args.entries)
          e.key.replaceFirst('@', ''): e.key.startsWith('@')
              ? tr(e.value is String && PayState.values.any((s) => s.name == e.value)
                  ? PayState.values.firstWhere((s) => s.name == e.value).label
                  : '${e.value}')
              : e.value,
      });
}
