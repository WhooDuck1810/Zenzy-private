import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/features/notifications/view/notification_banner.dart';
import 'package:zenzy_frontend/features/notifications/viewmodel/notification_alerts.dart';
import 'package:zenzy_frontend/ui/nav.dart';

const _friend = Alert(key: 'n1', type: 'FRIEND_REQUEST', body: 'Minh sent you a friend request', data: {'type': 'FRIEND_REQUEST'});
const _chat = Alert(key: 'msg:1', type: 'CHAT_MESSAGE', body: 'see you at 7', sender: 'Minh', data: {'conversation_id': 'c1'});

Future<void> _pumpApp(WidgetTester t) => t.pumpWidget(MaterialApp(
      navigatorKey: Nav.key,
      builder: (context, child) => NotificationBannerHost(child: child!),
      home: const Scaffold(body: SizedBox.expand()),
    ));

void main() {
  testWidgets('shows the type title and the short message, then hides by itself', (t) async {
    await _pumpApp(t);
    showNotificationBanner(_friend, onTap: () {});
    await t.pumpAndSettle();
    expect(find.text('Friend request'), findsOneWidget);
    expect(find.text('Minh sent you a friend request'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Minh sent you a friend request'), findsNothing);
  });

  testWidgets('a chat message shows the sender as the title; tapping opens it and closes the banner', (t) async {
    await _pumpApp(t);
    var opened = 0;
    showNotificationBanner(_chat, onTap: () => opened++);
    await t.pumpAndSettle();
    expect(find.text('Minh'), findsOneWidget);
    await t.tap(find.text('see you at 7'));
    await t.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('see you at 7'), findsNothing);
  });

  testWidgets('a new banner replaces the one on screen', (t) async {
    await _pumpApp(t);
    showNotificationBanner(_friend, onTap: () {});
    await t.pump(const Duration(milliseconds: 300));
    showNotificationBanner(_chat, onTap: () {});
    await t.pumpAndSettle();
    expect(find.text('Minh sent you a friend request'), findsNothing);
    expect(find.text('see you at 7'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
  });

  testWidgets('swiping up hides it', (t) async {
    await _pumpApp(t);
    showNotificationBanner(_friend, onTap: () {});
    await t.pumpAndSettle();
    await t.fling(find.text('Friend request'), const Offset(0, -80), 800);
    await t.pumpAndSettle();
    expect(find.text('Friend request'), findsNothing);
  });

  testWidgets('tapping a banner that opens another screen closes it at once', (t) async {
    await _pumpApp(t);
    showNotificationBanner(_friend,
        onTap: () => Nav.key.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('next')))));
    await t.pumpAndSettle();
    await t.tap(find.text('Minh sent you a friend request'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('next'), findsOneWidget);
    expect(find.text('Minh sent you a friend request'), findsNothing);
  });
}
