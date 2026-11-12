import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/models.dart';

void main() {
  test('API JSON parses into models', () {
    final e = Event.fromJson({
      'id': 'e1', 'host_id': 'u1', 'title': 'Pickup', 'type': 'SPORTS', 'latitude': 10.8, 'longitude': 106.7,
      'start_time': '2026-11-12T10:00:00.000Z', 'end_time': '2026-11-12T12:00:00.000Z', 'is_live': true,
      'max_participants': 10, 'participants_count': 3, 'spots_left': 7, 'status': 'OPEN',
      'host': {'id': 'u1', 'username': 'minh', 'display_name': 'Minh', 'avatar_url': null},
    });
    expect(e.isLive, isTrue);
    expect(e.host?.displayName, 'Minh');
    expect(e.spotsLeft, 7);

    final page = Paged.fromJson({'items': [{'id': 'p1', 'text': 'hi', 'created_at': 'x', 'like_count': 2}], 'next_cursor': 'c'}, Post.fromJson);
    expect(page.items.single.likeCount, 2);
    expect(page.nextCursor, 'c');

    final me = MeResponse.fromJson({
      'profile': {'id': 'u1', 'username': 'minh', 'display_name': 'Minh'},
      'privacy': {'ghost_mode': true, 'audience': 'CLOSE_FRIENDS', 'hidden_from': ['u2']},
      'notification_settings': {'CHAT_MESSAGE': false},
    });
    expect(me.privacy.ghostMode, isTrue);
    expect(me.privacy.hiddenFrom, ['u2']);
    expect(me.notificationSettings['CHAT_MESSAGE'], isFalse);
  });
}
