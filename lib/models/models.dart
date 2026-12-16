enum Frequency { daily, weekly, monthly }

extension FrequencyLabel on Frequency {
  String get label => switch (this) {
        Frequency.daily => 'Daily',
        Frequency.weekly => 'Weekly',
        Frequency.monthly => 'Monthly',
      };
}

enum PayState { paid, pending, overdue, upcoming }

extension PayStateLabel on PayState {
  String get label => switch (this) {
        PayState.paid => 'Paid',
        PayState.pending => 'Pending',
        PayState.overdue => 'Overdue',
        PayState.upcoming => 'Upcoming',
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
  });

  final String name;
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
    required this.cycleLabels,
    required this.members,
    required this.myRole,
    required this.payments,
    required this.payoutOrder,
    this.currentCycle = 0,
    this.membersCanChat = false,
    this.ended = false,
  });

  final String id;
  String name;
  final int amountPerMember;
  final Frequency frequency;
  final List<String> cycleLabels;
  final List<Member> members;
  final CommitteeRole myRole;

  /// payments[member][cycle]
  final List<List<PayState>> payments;

  /// payoutOrder[cycle] = member index who receives that cycle's pot.
  /// Only the cycles drawn so far are present.
  final List<int> payoutOrder;

  int currentCycle;
  bool membersCanChat;
  bool ended;

  bool get isAdmin => myRole == CommitteeRole.admin;
  int get pot => amountPerMember * members.length;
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
  const ActivityEntry({required this.time, required this.text});

  final String time;
  final String text;
}
