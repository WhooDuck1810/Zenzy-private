import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/features/shops/data/shop_repository.dart';

import '../../../support/fake_api.dart';

const _shop = {'id': 's1', 'name': 'Cafe', 'address': '1 Street', 'latitude': 10.8, 'longitude': 106.7};
const _deal = {'id': 'd1', 'shop_id': 's1', 'title': 'Happy hour', 'discount': '-20%', 'start_time': 'a', 'end_time': 'b', 'status': 'ACTIVE'};

Map<String, dynamic> _page(List<Map<String, dynamic>> items, [String? next]) => {'items': items, 'next_cursor': next};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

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
}
