import '../../profile/domain/friendship.dart';
import '../../profile/presentation/screens/widgets/collaborator_avatar_stack.dart';
import '../domain/expense.dart';
import '../domain/trip.dart';

/// Offline display names for a trip's member ids (owner uid, collaborator uid / e-mail):
/// me → "You", friends, names seen on the members' own expenses, e-mail / handle entries,
/// else a numbered generic label. Also feeds legacy payer-name matching ([idByName]).
class TripMemberDirectory {
  /// Split members, owner first; my duplicate uid / e-mail entries collapse into [myId].
  final List<String> memberIds;
  final String? myId;
  final Set<String> _myIds;
  final Map<String, String> _labels;
  final String _memberLabel;

  /// Lowercase known name → member id, for [SettleUp.payerOf] on legacy rows.
  final Map<String, String> idByName;

  TripMemberDirectory._(
    this.memberIds,
    this.myId,
    this._myIds,
    this._labels,
    this._memberLabel,
    this.idByName,
  );

  bool isMe(String id) =>
      _myIds.contains(id) || _myIds.contains(id.toLowerCase());

  String labelOf(String id) =>
      _labels[id] ??
      (isMe(id)
          ? _labels[myId] ?? id
          : (CollaboratorAvatarStack.looksLikeUid(id) ? _memberLabel : id));

  factory TripMemberDirectory.build({
    required Trip trip,
    required List<Expense> expenses,
    required List<FriendUserSummary> friends,
    required String youLabel,
    required String memberLabel,
    String? myUid,
    String? myEmail,
    String? myName,
  }) {
    final myIds = Trip.identitiesOf(myUid, myEmail);
    final myId = (myUid == null || myUid.isEmpty)
        ? null
        : trip.memberIdFor(myUid, email: myEmail);
    if (myId != null) myIds.add(myId);
    bool mine(String id) =>
        myIds.contains(id) || myIds.contains(id.toLowerCase());

    final members = <String>[];
    for (final id in trip.memberIds) {
      final entry = mine(id) ? myId! : id;
      if (!members.contains(entry)) members.add(entry);
    }

    // Names the members wrote on their own expenses (creator uid → name, payer id → name).
    final seen = <String, String>{};
    for (final e in expenses) {
      final creator = e.createdByName?.trim() ?? '';
      if (e.userId.isNotEmpty && creator.isNotEmpty) {
        seen.putIfAbsent(e.userId, () => creator);
      }
      final payer = e.paidByName?.trim() ?? '';
      final payerId = e.paidByUid?.trim() ?? '';
      if (payerId.isNotEmpty && payer.isNotEmpty) {
        seen.putIfAbsent(payerId, () => payer);
      }
    }

    final labels = <String, String>{};
    var unnamed = 0;
    String resolve(String id) {
      if (mine(id)) return youLabel;
      if (CollaboratorAvatarStack.matchFriend(id, friends) != null) {
        return CollaboratorAvatarStack.labelFor(id, friends);
      }
      final name = seen[id];
      if (name != null) return name;
      if (!CollaboratorAvatarStack.looksLikeUid(id)) {
        return CollaboratorAvatarStack.labelFor(id, friends);
      }
      unnamed++;
      return '$memberLabel $unnamed';
    }

    // Former members still referenced by expenses (left the trip, legacy creators).
    final referenced = {
      ...seen.keys,
      for (final e in expenses) ...?e.splitAmong,
      for (final e in expenses) ...?e.splitAmounts?.keys,
    };
    final strays = referenced.where((id) => !members.contains(id) && !mine(id));
    for (final id in [...members, ...strays]) {
      labels[id] = resolve(id);
    }

    final idByName = <String, String>{};
    void addName(String? name, String id) {
      final key = name?.trim().toLowerCase() ?? '';
      if (key.isNotEmpty) idByName.putIfAbsent(key, () => id);
    }

    for (final id in members) {
      final friend = CollaboratorAvatarStack.matchFriend(id, friends);
      addName(friend?.displayName, id);
      addName(friend?.username, id);
      addName(id.startsWith('@') ? id.substring(1) : id, id);
      if (id.contains('@') && !id.startsWith('@')) {
        addName(id.split('@').first, id);
      }
      addName(seen[id], id);
      if (id == myId) {
        addName(myName, id);
        addName(myEmail, id);
        if (myEmail != null && myEmail.contains('@')) {
          addName(myEmail.split('@').first, id);
        }
      }
    }

    return TripMemberDirectory._(
      members,
      myId,
      myIds,
      labels,
      memberLabel,
      idByName,
    );
  }
}
