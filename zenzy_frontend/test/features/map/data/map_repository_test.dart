import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/features/map/data/location_repository.dart';
import 'package:zenzy_frontend/features/map/data/map_repository.dart';
import 'package:zenzy_frontend/features/privacy/data/privacy_repository.dart';

import '../../../support/fake_api.dart';

const _user = {'id': 'u2', 'username': 'lan', 'display_name': 'Lan'};
const _shop = {'id': 's1', 'name': 'Cafe', 'address': '1 Street', 'latitude': 10.8, 'longitude': 106.7};

Map<String, dynamic> _page(List<Map<String, dynamic>> items, [String? next]) => {'items': items, 'next_cursor': next};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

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
    test('search sends the filters only when they are set', () async {
      final repo = MapRepository(api);
      api.response = _page([]);
      await repo.search('', 10.8, 106.7, eventTypes: {'STUDY', 'SPORTS'}, dealsOnly: true, radius: 3000);
      expect(api.sent.single.query, {
        'q': '',
        'latitude': 10.8,
        'longitude': 106.7,
        'type': null,
        'event_types': 'SPORTS,STUDY',
        'deals_only': 'true',
        'radius': 3000,
      });
    });
  });

  group('LocationRepository', () {
    test('send puts the latest position (spec 4.2)', () async {
      await LocationRepository(api).send(10.8, 106.7, 12.5);
      expect(sent(), ('PUT', 'me/location'));
      expect(api.sent.single.json, {'latitude': 10.8, 'longitude': 106.7, 'accuracy': 12.5});
    });
  });

  group('PrivacyRepository', () {
    test('get and update (UC-07)', () async {
      final repo = PrivacyRepository(api);
      api.response = {'ghost_mode': true, 'audience': 'CLOSE_FRIENDS', 'hidden_from': ['u9']};
      final p = await repo.get();
      expect(sent(), ('GET', 'me/privacy'));
      expect((p.ghostMode, p.audience, p.precise), (true, 'CLOSE_FRIENDS', true));
      expect(p.hiddenFrom, ['u9']);

      await repo.update({'ghost_mode': false});
      expect(sent(1), ('PUT', 'me/privacy'));
      expect(api.sent[1].json, {'ghost_mode': false});
    });
  });
}
