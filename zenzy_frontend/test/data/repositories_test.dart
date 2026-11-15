import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/repositories.dart';

import '../support/fake_api.dart';

const _user = {'id': 'u2', 'username': 'lan', 'display_name': 'Lan'};
const _post = {'id': 'p1', 'text': 'hi', 'created_at': '2026-11-15T00:00:00Z', 'like_count': 2, 'author': _user};
const _shop = {'id': 's1', 'name': 'Cafe', 'address': '1 Street', 'latitude': 10.8, 'longitude': 106.7};
const _deal = {'id': 'd1', 'shop_id': 's1', 'title': 'Happy hour', 'discount': '-20%', 'start_time': 'a', 'end_time': 'b', 'status': 'ACTIVE'};
const _conversation = {'id': 'c1', 'type': 'DIRECT', 'other_user': _user};
const _message = {'id': 'm1', 'conversation_id': 'c1', 'sender_id': 'u1', 'content': 'hello', 'created_at': 'x'};

Map<String, dynamic> _page(List<Map<String, dynamic>> items, [String? next]) => {'items': items, 'next_cursor': next};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

  group('UserRepository', () {
    test('profile and search', () async {
      final repo = UserRepository(api);
      api.response = {..._user, 'bio': 'hello', 'friendship_status': 'ACCEPTED', 'close_friend': true};
      final p = await repo.profile('u2');
      expect(sent(), ('GET', 'users/u2'));
      expect((p.user.username, p.bio, p.friendshipStatus, p.closeFriend), ('lan', 'hello', 'ACCEPTED', true));

      api.response = _page([_user]);
      final found = await repo.search('lan');
      expect(sent(1), ('GET', 'users'));
      expect(api.sent[1].query, {'username': 'lan'});
      expect(found.single.friendshipStatus, 'NONE');
    });
  });

  group('PrivacyRepository', () {
    test('get, update and sendLocation (UC-07, spec 4.2)', () async {
      final repo = PrivacyRepository(api);
      api.response = {'ghost_mode': true, 'audience': 'CLOSE_FRIENDS', 'hidden_from': ['u9']};
      final p = await repo.get();
      expect(sent(), ('GET', 'me/privacy'));
      expect((p.ghostMode, p.audience, p.precise), (true, 'CLOSE_FRIENDS', true));
      expect(p.hiddenFrom, ['u9']);

      await repo.update({'ghost_mode': false});
      expect(sent(1), ('PUT', 'me/privacy'));
      expect(api.sent[1].json, {'ghost_mode': false});

      await repo.sendLocation(10.8, 106.7, 12.5);
      expect(sent(2), ('PUT', 'me/location'));
      expect(api.sent[2].json, {'latitude': 10.8, 'longitude': 106.7, 'accuracy': 12.5});
    });
  });

  group('MapRepository', () {
    test('nearby asks for friends, events and shops within 5 km (SEQ-01)', () async {
      final repo = MapRepository(api);
      api.response = {
        'friends': [
          {'user': _user, 'latitude': 10.8, 'longitude': 106.7, 'updated_at': 'x'},
        ],
        'events': <Object>[],
        'shops': [_shop],
      };
      final f = await repo.nearby(10.8, 106.7);
      expect(sent(), ('GET', 'map/nearby'));
      expect(api.sent.single.query, {'latitude': 10.8, 'longitude': 106.7, 'radius': 5000, 'types': null});
      expect(f.offline, isFalse);
      expect((f.value.friends.single.user.id, f.value.shops.single.name), ('u2', 'Cafe'));
      expect(f.value.events, isEmpty);
    });

    test('nearby fails when offline and nothing was cached', () async {
      api.failWith = OfflineException();
      await expectLater(MapRepository(api).nearby(1, 2), throwsA(isA<OfflineException>()));
    });

    test('search passes the query, position and type', () async {
      final repo = MapRepository(api);
      api.response = _page([
        {'type': 'SHOP', 'id': 's1', 'name': 'Cafe', 'latitude': 10.8, 'longitude': 106.7, 'distance_m': 120},
      ]);
      final hits = await repo.search('cafe', 10.8, 106.7, type: 'SHOP');
      expect(sent(), ('GET', 'search'));
      expect(api.sent.single.query, {'q': 'cafe', 'latitude': 10.8, 'longitude': 106.7, 'type': 'SHOP'});
      expect((hits.single.type, hits.single.name, hits.single.distanceM), ('SHOP', 'Cafe', 120.0));
    });
  });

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

  group('ShopRepository (UC-12 to UC-15)', () {
    late ShopRepository repo;
    setUp(() => repo = ShopRepository(api));

    test('detail, mine, create and update', () async {
      api.response = {
        ..._shop,
        'active_deal': _deal,
        'menu': [
          {'name': 'Latte', 'price': 45000},
        ],
        'is_owner': true,
      };
      final s = await repo.detail('s1');
      expect(sent(), ('GET', 'shops/s1'));
      expect((s.name, s.status, s.activeDeal?.title, s.menu.single.name, s.isOwner), ('Cafe', 'APPROVED', 'Happy hour', 'Latte', true));

      api.response = _page([_shop]);
      expect((await repo.mine()).single.id, 's1');
      expect(sent(1), ('GET', 'me/shops'));

      api.response = _shop;
      await repo.create({'name': 'Cafe'});
      await repo.update('s1', {'hours': '8-22'});
      expect(sent(2), ('POST', 'shops'));
      expect(sent(3), ('PATCH', 'shops/s1'));
      expect(api.sent[3].json, {'hours': '8-22'});
    });

    test('deals, createDeal and endDeal', () async {
      api.response = _page([_deal]);
      expect((await repo.deals('s1')).single.discount, '-20%');
      expect(sent(), ('GET', 'shops/s1/deals'));
      expect(api.sent[0].query, {'status': 'ACTIVE'});

      api.response = _deal;
      await repo.createDeal('s1', 'Happy hour', '-20%', null, '2026-11-15T12:00:00Z');
      expect(sent(1), ('POST', 'shops/s1/deals'));
      expect(api.sent[1].json, {'title': 'Happy hour', 'discount': '-20%', 'start_time': null, 'end_time': '2026-11-15T12:00:00Z'});

      await repo.endDeal('s1', 'd1');
      expect(sent(2), ('PATCH', 'shops/s1/deals/d1'));
      expect(api.sent[2].json, {'status': 'CANCELLED'});
    });
  });

  group('PostRepository (UC-21)', () {
    late PostRepository repo;
    setUp(() => repo = PostRepository(api));

    test('the first feed page and later pages use the cursor', () async {
      api.response = _page([_post], 'c2');
      final first = await repo.feed('FRIENDS', null, 10.8, 106.7);
      expect(sent(), ('GET', 'posts'));
      expect(api.sent[0].query, {'feed': 'FRIENDS', 'latitude': 10.8, 'longitude': 106.7});
      expect((first.value.items.single.likeCount, first.value.nextCursor), (2, 'c2'));

      api.response = _page([]);
      final next = await repo.feed('FRIENDS', 'c2', 10.8, 106.7);
      expect(api.sent[1].query?['cursor'], 'c2');
      expect((next.offline, next.value.nextCursor), (false, null));
      expect(next.value.items, isEmpty);
    });

    test('one, byAuthor and saved', () async {
      api.response = _post;
      expect((await repo.one('p1')).author?.username, 'lan');
      api.response = _page([_post]);
      await repo.byAuthor('u2');
      await repo.saved();
      expect(sent(0), ('GET', 'posts/p1'));
      expect(api.sent[1].query, {'author_id': 'u2'});
      expect(sent(2), ('GET', 'me/saved-posts'));
    });

    test('create sends the idempotency key (NFR-06); edit and delete', () async {
      api.response = _post;
      await repo.create('hi', ['http://x/1.jpg'], 'Cafe', 10.8, 106.7, 'k1');
      expect(sent(), ('POST', 'posts'));
      expect(api.sent[0].key, 'k1');
      expect(api.sent[0].json, {'text': 'hi', 'photo_urls': ['http://x/1.jpg'], 'place_name': 'Cafe', 'latitude': 10.8, 'longitude': 106.7});
      await repo.edit('p1', 'new');
      await repo.delete('p1');
      expect(sent(1), ('PATCH', 'posts/p1'));
      expect(api.sent[1].json, {'text': 'new'});
      expect(sent(2), ('DELETE', 'posts/p1'));
    });

    test('like and save turn on with PUT and off with DELETE', () async {
      await repo.like('p1', true);
      await repo.like('p1', false);
      await repo.save('p1', true);
      await repo.save('p1', false);
      expect([for (var i = 0; i < 4; i++) sent(i)],
          [('PUT', 'posts/p1/like'), ('DELETE', 'posts/p1/like'), ('PUT', 'posts/p1/save'), ('DELETE', 'posts/p1/save')]);
    });

    test('comments and comment', () async {
      api.response = _page([
        {'id': 'cm1', 'text': 'nice', 'created_at': 'x', 'author': _user},
      ]);
      expect((await repo.comments('p1')).single.text, 'nice');
      api.response = {'id': 'cm2', 'text': 'wow', 'created_at': 'x'};
      final c = await repo.comment('p1', 'wow');
      expect(sent(0), ('GET', 'posts/p1/comments'));
      expect(sent(1), ('POST', 'posts/p1/comments'));
      expect(api.sent[1].json, {'text': 'wow'});
      expect((c.id, c.author), ('cm2', null));
    });
  });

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

  group('NotificationRepository (UC-22)', () {
    test('list, read, readAll and settings', () async {
      final repo = NotificationRepository(api);
      api.response = {
        'items': [
          {'id': 'n1', 'type': 'FRIEND_REQUEST', 'payload': {'user_id': 'u2'}, 'created_at': 'x'},
        ],
        'unread_count': 3,
      };
      final f = await repo.list();
      expect(sent(), ('GET', 'notifications'));
      expect((f.value.unreadCount, f.value.items.single.type, f.value.items.single.payload['user_id']), (3, 'FRIEND_REQUEST', 'u2'));
      expect(f.value.withItems(const []).unreadCount, 3);

      await repo.readAll();
      await repo.read('n1');
      expect(sent(1), ('POST', 'notifications/read-all'));
      expect(sent(2), ('PATCH', 'notifications/n1'));
      expect(api.sent[2].json, {'read': true});

      api.response = {'CHAT_MESSAGE': false, 'EVENT_UPDATE': true};
      expect(await repo.settings(), {'CHAT_MESSAGE': false, 'EVENT_UPDATE': true});
      expect(sent(3), ('GET', 'me/notification-settings'));
      await repo.setSetting('CHAT_MESSAGE', true);
      expect(sent(4), ('PUT', 'me/notification-settings'));
      expect(api.sent[4].json, {'CHAT_MESSAGE': true});
    });
  });

  group('ReportRepository (UC-16)', () {
    test('report sends the target, reason and an idempotency key', () async {
      api.response = {'created': true};
      final r = await ReportRepository(api).report('POST', 'p1', 'SPAM', 'ads');
      expect(sent(), ('POST', 'reports'));
      expect(api.sent.single.json, {'target_type': 'POST', 'target_id': 'p1', 'reason': 'SPAM', 'note': 'ads'});
      expect(api.sent.single.key, isNotEmpty);
      expect(r.created, isTrue);
    });
  });
}
