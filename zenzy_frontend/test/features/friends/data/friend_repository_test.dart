import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/features/friends/data/friend_repository.dart';

import '../../../support/fake_api.dart';

const _user = {'id': 'u2', 'username': 'lan', 'display_name': 'Lan'};

Map<String, dynamic> _page(List<Map<String, dynamic>> items, [String? next]) => {'items': items, 'next_cursor': next};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

  group('FriendRepository (UC-05)', () {
    late FriendRepository repo;
    setUp(() => repo = FriendRepository(api));

    test('friends lists by status', () async {
      api.response = _page([
        {'request_id': 'r1', 'user': _user, 'status': 'PENDING', 'direction': 'INCOMING'},
      ]);
      final f = await repo.friends('PENDING');
      expect(sent(), ('GET', 'friends'));
      expect(api.sent.single.query, {'status': 'PENDING'});
      expect((f.value.items.single.requestId, f.value.items.single.direction), ('r1', 'INCOMING'));
    });

    test('request, respond, remove and close friend', () async {
      await repo.request('u2');
      await repo.respond('r1', true);
      await repo.respond('r1', false);
      await repo.remove('u2');
      await repo.setClose('u2', true);
      expect(sent(0), ('POST', 'friends/requests'));
      expect(api.sent[0].json, {'receiver_id': 'u2'});
      expect(sent(1), ('PATCH', 'friends/requests/r1'));
      expect(api.sent[1].json, {'action': 'ACCEPT'});
      expect(api.sent[2].json, {'action': 'REJECT'});
      expect(sent(3), ('DELETE', 'friends/u2'));
      expect(sent(4), ('PUT', 'friends/u2/close'));
      expect(api.sent[4].json, {'close': true});
    });

    test('blocks, block and unblock', () async {
      api.response = _page([
        {'user': _user},
      ]);
      expect((await repo.blocks()).single.user.id, 'u2');
      await repo.block('u2');
      await repo.unblock('u2');
      expect(sent(0), ('GET', 'blocks'));
      expect(sent(1), ('POST', 'blocks'));
      expect(api.sent[1].json, {'user_id': 'u2'});
      expect(sent(2), ('DELETE', 'blocks/u2'));
    });
  });
}
