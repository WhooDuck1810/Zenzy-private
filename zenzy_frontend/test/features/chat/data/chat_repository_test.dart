import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/features/chat/data/chat_repository.dart';

import '../../../support/fake_api.dart';

const _user = {'id': 'u2', 'username': 'lan', 'display_name': 'Lan'};
const _conversation = {'id': 'c1', 'type': 'DIRECT', 'other_user': _user};
const _message = {'id': 'm1', 'conversation_id': 'c1', 'sender_id': 'u1', 'content': 'hello', 'created_at': 'x'};

Map<String, dynamic> _page(List<Map<String, dynamic>> items, [String? next]) => {'items': items, 'next_cursor': next};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

  group('ChatRepository (UC-06)', () {
    late ChatRepository repo;
    setUp(() => repo = ChatRepository(api));

    test('conversations, openDirect and createGroup', () async {
      api.response = _page([_conversation]);
      final f = await repo.conversations('DIRECT');
      expect(sent(), ('GET', 'conversations'));
      expect(api.sent[0].query, {'type': 'DIRECT'});
      expect(f.value.items.single.otherUser?.username, 'lan');

      api.response = _conversation;
      await repo.openDirect('u2');
      expect(api.sent[1].json, {'type': 'DIRECT', 'member_ids': ['u2']});
      await repo.createGroup('Team', ['u2', 'u3']);
      expect(sent(2), ('POST', 'conversations'));
      expect(api.sent[2].json, {'type': 'GROUP', 'member_ids': ['u2', 'u3'], 'name': 'Team'});
    });

    test('messages: latest page, then older pages with before', () async {
      api.response = {
        'items': [_message],
        'next_before': 'm0',
      };
      final first = await repo.messages('c1');
      expect(sent(), ('GET', 'conversations/c1/messages'));
      expect(api.sent[0].query, {'limit': 50});
      expect((first.value.items.single.content, first.value.nextBefore), ('hello', 'm0'));
      await repo.messages('c1', before: 'm0');
      expect(api.sent[1].query, {'limit': 50, 'before': 'm0'});
    });

    test('markRead never throws; mute and hide', () async {
      await repo.mute('c1', true);
      await repo.hide('c1');
      expect(sent(0), ('PATCH', 'conversations/c1'));
      expect(api.sent[0].json, {'muted': true});
      expect(sent(1), ('DELETE', 'conversations/c1'));
      api.failWith = OfflineException();
      await repo.markRead('c1');
      expect(sent(2), ('POST', 'conversations/c1/read'));
    });

    test('send posts the message with an idempotency key', () async {
      api.response = _message;
      final m = await repo.send('c1', 'hello');
      expect(sent(), ('POST', 'conversations/c1/messages'));
      expect(api.sent.single.json, {'content': 'hello'});
      expect(api.sent.single.key, isNotEmpty);
      expect((m.id, m.pending), ('m1', false));
      expect(repo.queued.value, isEmpty);
    });

    test('a message written offline is queued, then sent once with the same key (NFR-06)', () async {
      await repo.loadQueue();
      api.failWith = OfflineException();
      final m = await repo.send('c1', 'later');
      expect(m.pending, isTrue);
      expect(repo.queued.value.single.content, 'later');
      final key = api.sent.single.key;

      await repo.flush();
      expect(repo.queued.value, hasLength(1), reason: 'still offline: the message stays queued');

      api.failWith = null;
      api.response = _message;
      await repo.flush();
      expect(repo.queued.value, isEmpty);
      expect(api.sent.last.key, key);
      expect(api.sent.last.json, {'content': 'later'});
    });

    test('a queued message the server rejects is dropped so the queue does not get stuck', () async {
      api.failWith = OfflineException();
      await repo.send('c1', 'one');
      await repo.send('c1', 'two');
      expect(repo.queued.value, hasLength(2));
      api.failWith = ApiException(403, 'BLOCKED', 'Blocked');
      await repo.flush();
      expect(repo.queued.value, isEmpty);
    });

    test('two flushes at once do not send a message twice', () async {
      api.failWith = OfflineException();
      await repo.send('c1', 'one');
      api
        ..failWith = null
        ..response = _message
        ..sent.clear();
      await Future.wait([repo.flush(), repo.flush()]);
      expect(api.sent, hasLength(1));
    });

    test('server errors on send are not queued', () async {
      api.failWith = ApiException(403, 'BLOCKED', 'Blocked');
      await expectLater(repo.send('c1', 'x'), throwsA(isA<ApiException>()));
      expect(repo.queued.value, isEmpty);
    });
  });
}
