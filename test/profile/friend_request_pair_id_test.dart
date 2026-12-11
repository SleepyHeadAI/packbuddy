import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/features/profile/data/friend_service.dart';
import 'package:packbuddy/features/profile/domain/friendship.dart';

/// K10: one friendship document per pair (`<smaller uid>_<larger uid>`, enforced in rules).
void main() {
  test('pair id is the alphabetically sorted uid pair', () {
    expect(Friendship.generateId('bob', 'alice'), 'alice_bob');
    expect(Friendship.generateId('alice', 'bob'), 'alice_bob');
  });

  test(
    'a repeated or reverse request never duplicates; the reverse one accepts',
    () async {
      final fs = FakeFirebaseFirestore();
      final service = FriendService(firestore: fs);

      expect(
        await service.sendFriendRequest(currentUid: 'bob', targetUid: 'alice'),
        isTrue,
      );
      expect(
        await service.sendFriendRequest(currentUid: 'bob', targetUid: 'alice'),
        isTrue,
      );
      final docs = (await fs.collection('friendships').get()).docs;
      expect(docs.map((d) => d.id), ['alice_bob']);
      expect(docs.single.data()['status'], 'pending');

      expect(
        await service.sendFriendRequest(currentUid: 'alice', targetUid: 'bob'),
        isTrue,
      );
      final after = (await fs.collection('friendships').get()).docs;
      expect(after, hasLength(1));
      expect(after.single.data()['status'], 'accepted');
      expect(after.single.data()['requesterId'], 'bob');
    },
  );
}
