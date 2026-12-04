import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/data/realtime.dart';
import 'package:zenzy_frontend/features/notifications/viewmodel/notification_alerts.dart';

AppNotification _notif(String id, {String type = 'FRIEND_REQUEST', String message = 'Minh sent you a friend request', Json extra = const {}}) =>
    AppNotification(id: id, type: type, payload: {'message': message, ...extra}, createdAt: '2026-12-04T10:00:00Z');

ChatMessage _chat(String id, {String conv = 'c1', String sender = 'u2', String text = 'see you at 7', String? name = 'Minh'}) =>
    ChatMessage(Message(id: id, conversationId: conv, senderId: sender, content: text, createdAt: '2026-12-04T10:00:00Z'), senderName: name);

void main() {
  late StreamController<RtEvent> events;
  late NotificationAlerts alerts;
  final banners = <Alert>[];
  final system = <Alert>[];
  var foreground = true;
  String? active;
  var onList = false;
  final muted = <String>{};
  final off = <String>{};

  setUp(() {
    events = StreamController<RtEvent>();
    banners.clear();
    system.clear();
    foreground = true;
    active = null;
    onList = false;
    muted.clear();
    off.clear();
    alerts = NotificationAlerts(
      events: events.stream,
      myId: () => 'me',
      activeConversation: () => active,
      isMuted: muted.contains,
      typeEnabled: (t) => !off.contains(t),
      inForeground: () => foreground,
      onNotificationsScreen: () => onList,
      showBanner: banners.add,
      showSystem: system.add,
    );
  });

  tearDown(() => alerts.dispose());

  test('in the app a new notification shows a compact banner with the data to open it', () {
    alerts.handle(NewNotification(_notif('n1', type: 'EVENT_JOIN_REQUEST', message: 'Lan wants to join "Football"', extra: {'event_id': 'e1'})));
    expect(system, isEmpty);
    expect(banners.single.type, 'EVENT_JOIN_REQUEST');
    expect(banners.single.body, 'Lan wants to join "Football"');
    expect(banners.single.data, {'type': 'EVENT_JOIN_REQUEST', 'notification_id': 'n1', 'event_id': 'e1'});
  });

  test('in the background it shows a system notification instead', () {
    foreground = false;
    alerts.handle(NewNotification(_notif('n1')));
    expect(banners, isEmpty);
    expect(system.single.key, 'n1');
  });

  test('each notification is shown once', () {
    alerts.handle(NewNotification(_notif('n1')));
    alerts.handle(NewNotification(_notif('n1')));
    expect(banners, hasLength(1));
  });

  test('a type turned off in Notification settings shows nothing (US-22)', () {
    off.add('FRIEND_REQUEST');
    alerts.handle(NewNotification(_notif('n1')));
    foreground = false;
    alerts.handle(NewNotification(_notif('n2')));
    expect(banners, isEmpty);
    expect(system, isEmpty);
  });

  test('no banner while the notification list is on screen, it updates by itself', () {
    onList = true;
    alerts.handle(NewNotification(_notif('n1')));
    expect(banners, isEmpty);
  });

  test('a chat message from someone else shows the sender and the shortened text', () {
    alerts.handle(_chat('m1', text: 'see   you\nat 7'));
    expect(banners.single.sender, 'Minh');
    expect(banners.single.body, 'see you at 7');
    expect(banners.single.data, {'type': 'CHAT_MESSAGE', 'conversation_id': 'c1'});
  });

  test('own messages, muted chats and the open chat show nothing', () {
    alerts.handle(_chat('m1', sender: 'me'));
    muted.add('c2');
    alerts.handle(_chat('m2', conv: 'c2'));
    active = 'c3';
    alerts.handle(_chat('m3', conv: 'c3'));
    expect(banners, isEmpty);
  });

  test('the open chat still notifies once the app is in the background', () {
    active = 'c1';
    foreground = false;
    alerts.handle(_chat('m1'));
    expect(system.single.type, 'CHAT_MESSAGE');
  });

  test('long text is cut to one short line', () {
    final long = 'a' * 300;
    expect(NotificationAlerts.shorten(long).length, NotificationAlerts.maxBody);
    expect(NotificationAlerts.shorten(long).endsWith('…'), isTrue);
    expect(NotificationAlerts.shorten('short'), 'short');
  });

  test('events from the socket stream are handled', () async {
    events.add(NewNotification(_notif('n9')));
    await Future<void>.delayed(Duration.zero);
    expect(banners.single.key, 'n9');
  });
}
