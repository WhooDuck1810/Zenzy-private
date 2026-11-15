import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/features/notifications/data/notification_repository.dart';

import '../../../support/fake_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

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
}
