import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/repositories.dart';

import '../support/fake_api.dart';

const _user = {'id': 'u2', 'username': 'lan', 'display_name': 'Lan'};
const _shop = {'id': 's1', 'name': 'Cafe', 'address': '1 Street', 'latitude': 10.8, 'longitude': 106.7};
const _deal = {'id': 'd1', 'shop_id': 's1', 'title': 'Happy hour', 'discount': '-20%', 'start_time': 'a', 'end_time': 'b', 'status': 'ACTIVE'};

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
