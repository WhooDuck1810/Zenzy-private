import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../report/view/report_sheet.dart';
import '../../../ui/time.dart';
import '../viewmodel/chat_room_view_model.dart';

/// Một phòng chat (UC-06). Chỉ vẽ giao diện và theo dõi việc cuộn; tin nhắn, hàng đợi offline và việc
/// gửi nằm ở [ChatRoomViewModel].
class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key, required this.route});
  final ConversationRoute route;
  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  ConversationRoute get r => widget.route;
  late final vm = ChatRoomViewModel(
    app.chat,
    app.users,
    app,
    realtime: app.realtime.events,
    conversationId: r.id,
    isGroup: r.otherUserId == null,
    myId: app.me.value?.id,
  );
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    vm.draft = r.draft;
    // Danh sách đảo ngược: cuộn gần hết là tới các tin cũ nhất, tải thêm.
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 300) vm.loadOlder();
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    vm.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!vm.canSend) return;
    if (!await vm.send() && vm.error != null) toast(errorText(vm.error!));
  }

  void _menu() {
    showSheet<void>((context, _) => Col([
          if (r.otherUserId != null) ...[
            SettingRow(tr('View profile'), icon: 's03/user', onTap: () {
              closeSheet(context);
              Nav.go(ProfileRoute(r.otherUserId));
            }),
            SettingRow(tr('Report user'), icon: 's05/eye_off', danger: true, onTap: () {
              closeSheet(context);
              showReport('USER', r.otherUserId!);
            }),
          ],
          if (r.eventId != null)
            SettingRow(tr('View event'), icon: 's03/calendar_check', onTap: () {
              closeSheet(context);
              Nav.go(EventDetailRoute(r.eventId!));
            }),
          SettingRow(tr('Mute'), icon: 's11/bell_off', onTap: () async {
            closeSheet(context);
            toast(await vm.mute() ? tr('Muted') : errorText(vm.error!));
          }),
        ], fill: true));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final shown = vm.shown;
          return Screen(
            child: ImePadding(
              child: Col([
                TopBar(r.title,
                    onBack: Nav.back,
                    subtitle: vm.isGroup ? tr(r.eventId != null ? 'Event chat' : 'Group chat') : null,
                    actions: [IconBtn('conv/ellipsis_vertical', 'More', _menu, bg: Z.white)]),
                OfflineBanner(vm.showOffline, onRetry: vm.flush),
                Expanded(
                  child: vm.loading
                      ? const SkeletonList(rows: 3)
                      : vm.loadError != null && shown.isEmpty
                          ? ErrorState(errorText(vm.loadError!), () => Nav.replace(r))
                          : shown.isEmpty
                              ? SingleChildScrollView(
                                  child: EmptyState('Say hi 👋', tr('Messages are delivered instantly when your friend is online.'),
                                      icon: 's10/message_circle'),
                                )
                              : ListView.separated(
                                  controller: scroll,
                                  reverse: true,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  itemCount: shown.length,
                                  separatorBuilder: (_, _) => gap(10),
                            itemBuilder: (_, i) {
                              final m = shown[i];
                              final mine = vm.isMine(m);
                              return Padding(
                                key: ValueKey(m.id),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Col([
                                  if (!mine && vm.isGroup)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      child: T(vm.senderName(m.senderId), 12, Z.purple, w: semiBold),
                                    ),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 290),
                                    child: Bx(
                                      br: BorderRadius.only(
                                        topLeft: const Radius.circular(18),
                                        topRight: const Radius.circular(18),
                                        bottomLeft: Radius.circular(mine ? 18 : 5),
                                        bottomRight: Radius.circular(mine ? 5 : 18),
                                      ),
                                      bg: mine ? Z.coral : Z.lavender,
                                      pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      child: T(m.content, 14, mine ? Z.white : Z.navy, lh: 1.45),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: T(m.pending ? tr('Waiting for connection…') : Time.clock(m.createdAt), 12, m.pending ? Z.coral : Z.secondary),
                                  ),
                                ], gap: 4, cross: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, fill: true),
                              );
                            },
                                ),
                ),
                ColoredBox(
                  color: Z.white,
                  child: Col([
                    const ZDivider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Rw([
                        Expanded(child: Field(vm.draft, vm.setDraft, vm.isGroup ? 'Message the group...' : 'Message...', maxLength: 2000)),
                        Semantics(
                          button: true,
                          label: tr('Send'),
                          child: Bx(
                            w: 48,
                            h: 48,
                            r: 16,
                            bg: vm.canSend ? Z.coral : Z.lavender,
                            shadow: zShadow(alpha(Z.coral, 0.25), 8, 4),
                            align: Alignment.center,
                            onTap: _send,
                            child: const Svg('conv/arrow_up'),
                          ),
                        ),
                      ], gap: 10, fill: true),
                    ),
                    const NavBarSpace(),
                  ], fill: true),
                ),
              ], fill: true, max: true),
            ),
          );
        },
      );
}
