import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/bottom_nav.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../../../ui/state.dart';
import '../../../ui/time.dart';
import '../viewmodel/conversations_view_model.dart';

const _tabLabels = ['All', 'Groups', 'Event Chats'];

String conversationTitle(Conversation c) =>
    c.type == 'DIRECT' ? (c.otherUser?.displayName ?? c.name ?? tr('Chat')) : (c.name ?? tr('Group'));

/// Danh sách hội thoại (UC-06). Chỉ vẽ giao diện; trạng thái nằm ở [ConversationsViewModel].
class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  late final vm = ConversationsViewModel(app.chat, app.realtime.events);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<bool> Function() action) async {
    if (!await action() && vm.error != null) toast(errorText(vm.error!));
  }

  void _actions(Conversation c) {
    showSheet<void>((context, _) => Col([
          T(conversationTitle(c), 18, Z.navy, w: bold),
          SettingRow(tr(c.muted ? 'Unmute' : 'Mute'), icon: 's11/bell_off', onTap: () {
            closeSheet(context);
            _run(() => vm.toggleMute(c));
          }),
          SettingRow(tr('Remove from my list'), icon: 's11/trash_2', danger: true, onTap: () {
            closeSheet(context);
            _run(() => vm.hide(c));
          }),
        ], fill: true));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => TabScaffold(ZTab.chat, [
          HeaderTitle('Messages', actions: [
            IconBtn('s11/search', 'Find friends', () => Nav.go(const FriendsRoute(2)), bg: Z.canvas),
            IconBtn('s11/pencil', 'New message', () => Nav.go(const NewChatRoute()), bg: Z.canvas),
          ]),
          Tabs([for (final t in _tabLabels) tr(t)], vm.tab.index, (i) => vm.selectTab(ConversationsTab.values[i])),
          Expanded(
            child: switch (vm.state) {
              Loading() => const SkeletonList(),
              Failed(:final error) => ErrorState(errorText(error), vm.reload),
              Ready() => Col([
                  OfflineAware(vm.offline, vm.reload),
                  Expanded(
                    child: Refreshable(
                      onRefresh: vm.refresh,
                      child: vm.conversations.isEmpty
                          ? ListView(padding: EdgeInsets.zero, children: [
                              EmptyState('No messages yet', tr('Connect with friends nearby to start chatting!'),
                                  action: tr('Start a chat'), icon: 's10/message_circle', onAction: () => Nav.go(const NewChatRoute())),
                            ])
                          : ListView(padding: EdgeInsets.zero, children: [for (final c in vm.conversations) _row(c)]),
                    ),
                  ),
                ], fill: true, max: true),
            },
          ),
        ]),
      );

  Widget _row(Conversation c) {
    final mine = c.lastMessage?.senderId == app.me.value?.id;
    return Col([
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Nav.go(ConversationRoute(c.id, conversationTitle(c), eventId: c.eventId, otherUserId: c.otherUser?.id)),
        onLongPress: () => _actions(c),
        child: Bx(
          w: double.infinity,
          bg: Z.white,
          pad: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Rw([
            if (c.type == 'DIRECT')
              Avatar(c.otherUser, 50)
            else
              Bx(
                w: 50,
                h: 50,
                circle: true,
                bg: c.type == 'EVENT' ? Z.coral : Z.purple,
                align: Alignment.center,
                child: Svg(c.type == 'EVENT' ? 's03/calendar_check' : 's03/users', w: 22, h: 22, tint: Z.white),
              ),
            Expanded(
              child: Col([
                Rw([
                  Expanded(child: T(conversationTitle(c) + (c.type != 'DIRECT' ? ' (${c.memberCount})' : ''), 15, Z.navy, w: bold, maxLines: 1)),
                  if (c.muted) const Svg('s11/bell_off', w: 14, h: 14),
                  T(Time.ago(c.lastMessage?.createdAt ?? c.updatedAt), 12, c.unreadCount > 0 ? Z.coral : Z.purple),
                ], gap: 6, fill: true),
                Rw([
                  Expanded(
                    child: T((mine ? '${tr('You')}: ' : '') + (c.lastMessage?.content ?? tr('No messages yet')), 13, c.unreadCount > 0 ? Z.navy : Z.purple,
                        maxLines: 1),
                  ),
                  if (c.unreadCount > 0)
                    Bx(r: 10, bg: Z.coral, pad: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), child: T('${c.unreadCount}', 12, Z.white, w: bold)),
                ], gap: 8, fill: true),
              ], gap: 4),
            ),
          ], gap: 12, fill: true),
        ),
      ),
      const ZDivider(),
    ], fill: true);
  }
}
