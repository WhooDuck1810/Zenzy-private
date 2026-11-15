import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../../../ui/state.dart';
import '../../../ui/time.dart';
import '../viewmodel/notifications_view_model.dart';

(String, Color) _iconOf(AppNotification n) => switch (n.type) {
      'CHAT_MESSAGE' => ('s12/message_circle', blush),
      'EVENT_JOIN_REQUEST' || 'EVENT_REQUEST_RESULT' || 'EVENT_UPDATE' => ('s12/calendar', sky),
      'FRIEND_REQUEST' || 'FRIEND_ACCEPTED' => ('s03/users', mint),
      'SHOP_REVIEW' => ('s12/ticket', peach),
      _ => ('s07/shield_check', Z.lavender),
    };

/// Icon trắng gốc của Figma cần tô màu để thấy được trên nền nhạt.
Color? _tintOf(AppNotification n) => switch (n.type) {
      'FRIEND_REQUEST' || 'FRIEND_ACCEPTED' => green,
      'CHAT_MESSAGE' || 'EVENT_JOIN_REQUEST' || 'EVENT_REQUEST_RESULT' || 'EVENT_UPDATE' || 'SHOP_REVIEW' => null,
      _ => Z.purple,
    };

/// Thông báo trong app (UC-22) — Figma 12. Chỉ vẽ giao diện; danh sách và việc đánh dấu đã đọc nằm ở
/// [NotificationsViewModel].
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final vm = NotificationsViewModel(app.notifications, app.realtime.events, onAllRead: app.markNotificationsRead);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  void _open(AppNotification n) => openFromNotification(vm.open(n));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => TabScaffold(null, [
          HeaderTitle('Notifications', actions: [
            IconBtn('s13/settings', 'Notification settings', () => Nav.go(const NotificationSettingsRoute()), bg: Z.canvas),
          ]),
          Bx(
            w: double.infinity,
            bg: Z.white,
            pad: const EdgeInsets.symmetric(horizontal: 24),
            align: Alignment.centerRight,
            child: Bx(minH: 40, align: Alignment.center, onTap: vm.markAllRead, child: const T('Mark all read', 13, Z.coral, w: semiBold)),
          ),
          const ZDivider(),
          Expanded(
            child: switch (vm.state) {
              Loading() => const SkeletonList(),
              Failed(:final error) => ErrorState(errorText(error), vm.reload),
              Ready() => Col([
                  OfflineAware(vm.offline, vm.reload),
                  Expanded(
                    child: Refreshable(
                      onRefresh: vm.refresh,
                      child: ListView(padding: EdgeInsets.zero, children: [
                        if (vm.items.isEmpty)
                          EmptyState("You're all caught up", tr('Join requests, friend requests and moderation results will appear here.'),
                              icon: 's10/bell'),
                        for (final n in vm.items) ...[
                          Bx(
                            w: double.infinity,
                            bg: n.readAt == null ? const Color(0xFFFFFBFB) : Z.white,
                            pad: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            onTap: () => _open(n),
                            child: Rw([
                              Bx(w: 42, h: 42, circle: true, bg: _iconOf(n).$2, align: Alignment.center, child: Svg(_iconOf(n).$1, w: 20, h: 20, tint: _tintOf(n))),
                              Expanded(
                                child: Col([
                                  T(n.message, 13, Z.navy, w: n.readAt == null ? semiBold : medium, lh: 1.35),
                                  T(Time.ago(n.createdAt), 11, Z.secondary),
                                ], gap: 3),
                              ),
                              if (n.readAt == null) const Svg('s12/coral_dot'),
                            ], gap: 12, fill: true),
                          ),
                          const ZDivider(),
                        ],
                      ]),
                    ),
                  ),
                ], fill: true, max: true),
            },
          ),
        ]),
      );
}
