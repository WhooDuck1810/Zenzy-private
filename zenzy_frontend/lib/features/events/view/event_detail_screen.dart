import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../map/view/map_helpers.dart';
import '../../map/view/widgets/mini_map.dart';
import '../../map/view/widgets/place_visuals.dart';
import '../../report/view/report_sheet.dart';
import '../../../ui/state.dart';
import '../../../ui/time.dart';
import '../viewmodel/event_detail_view_model.dart';
import 'widgets/event_widgets.dart';
import '../../notifications/view/notification_permission.dart';

/// UC-08 chi tiết sự kiện, kèm UC-09 tham gia, UC-10 huỷ/rời và công cụ của người tổ chức (UC-11).
/// Chỉ vẽ giao diện; trạng thái và thao tác nằm ở [EventDetailViewModel].
class EventDetailPage extends StatefulWidget {
  const EventDetailPage({super.key, required this.id});
  final String id;
  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  late final vm = EventDetailViewModel(app.events, app.realtime.events, widget.id);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  /// Chạy một thao tác của ViewModel rồi báo kết quả cho người dùng.
  Future<void> _run(Future<bool> Function() action, String done) async {
    final ok = await action();
    if (ok) {
      toast(tr(done));
      // Spec 3.2: hỏi quyền thông báo sau yêu cầu tham gia đầu tiên (một lần), để biết khi được duyệt.
      if (action == vm.join) askNotificationPermission();
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: switch (vm.state) {
            Loading() => const Col([TopBar('Event', onBack: Nav.back), SkeletonList(rows: 3)], fill: true),
            Failed(:final error) => Col([const TopBar('Event', onBack: Nav.back), ErrorState(errorText(error), vm.reload)], fill: true),
            Ready(:final value) => _body(value),
          },
        ),
      );

  Widget _body(Event e) {
    final isHost = EventDetailViewModel.isHost(e);
    final approved = vm.approved;
    final pending = vm.pendingCount;
    final active = EventDetailViewModel.isActive(e);
    return Col([
      Expanded(
        child: SingleChildScrollView(
          child: Col([
            SizedBox(
              width: double.infinity,
              height: e.coverUrl == null ? 170 : 220,
              child: Stack(children: [
                Positioned.fill(child: PlaceHero(icon: eventIcon(e), photo: e.coverUrl, gradient: eventGradient(e.type))),
                Col([
                  const StatusBarSpace(darkIcons: false),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Rw([
                      const IconBtn('s09/back', 'Back', Nav.back, bg: Z.white),
                      if (!isHost)
                        IconBtn('s10/ellipsis', 'Report', () => showReport('EVENT', e.id), bg: Z.white)
                      else if (active)
                        IconBtn('s10/ellipsis', 'More', () => _hostMenu(e), bg: Z.white),
                    ], fill: true, main: MainAxisAlignment.spaceBetween),
                  ),
                ], fill: true),
                Positioned(
                  left: 16,
                  bottom: 16,
                  child: Rw([
                    Tag(typeLabel(e.type).toUpperCase(), bg: Z.white, fg: Z.purple),
                    if (e.audience == 'CLOSE_FRIENDS') Tag(tr('Close friends only'), bg: Z.white, fg: Z.coral),
                  ], gap: 8),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Col([
                StatusChip(e),
                T(e.title, 24, Z.navy, w: bold, lh: 1.18, ls: -0.6),
                if (e.description.trim().isNotEmpty) T(e.description, 13, Z.secondary, lh: 1.5),
                if (e.status == 'CANCELLED' && e.cancelReason != null) T('${tr('Cancelled')}: ${e.cancelReason}', 12, Z.coral),
                Bx(
                  w: double.infinity,
                  r: 16,
                  bg: Z.lavender,
                  pad: const EdgeInsets.all(12),
                  child: Rw([
                    const Bx(w: 36, h: 36, r: 11, bg: Z.white, align: Alignment.center, child: Svg('s09/calendar_days')),
                    Expanded(
                      child: Col([
                        T(Time.day(e.startTime), 13, Z.navy, w: semiBold),
                        T('${Time.clock(e.startTime)} – ${Time.clock(e.endTime)}', 12, Z.purple),
                      ], gap: 3),
                    ),
                  ], gap: 10, fill: true),
                ),
                Bx(
                  w: double.infinity,
                  r: 16,
                  bg: Z.white,
                  border: Z.line2,
                  pad: const EdgeInsets.all(12),
                  onTap: () => showOnMap(eventAt(e)),
                  child: Rw([
                    const Bx(w: 36, h: 36, r: 11, bg: Z.lavender, align: Alignment.center, child: Svg('s09/map_pin', tint: Z.purple)),
                    Expanded(
                      child: Col([
                        T(e.placeName.trim().isEmpty ? tr('Pinned location') : e.placeName, 13, Z.navy, w: semiBold),
                        T('${Time.distance(eventAt(e).distanceTo(app.center))} ${tr('away')} · ${tr('View on map')}', 12, Z.secondary),
                      ], gap: 3),
                    ),
                    Bx(
                      minH: 44,
                      align: Alignment.center,
                      onTap: () => openDirections(eventAt(e)),
                      child: const T('Directions', 12, Z.coral, w: semiBold),
                    ),
                  ], gap: 10, fill: true),
                ),
                MiniMap(eventAt(e)),
                if (e.host != null)
                  Bx(
                    onTap: () => Nav.go(ProfileRoute(e.host!.id)),
                    child: Rw([
                      Avatar(e.host, 40),
                      Expanded(
                        child: Col([const T('Organized by', 12, Z.secondary), T(isHost ? tr('You') : e.host!.displayName, 13, Z.navy, w: semiBold)], gap: 2),
                      ),
                    ], gap: 10, fill: true),
                  ),
                SectionTitle('${tr('Participants')} · ${e.participantsCount}',
                    action: isHost ? tr('Manage') : null, onAction: () => Nav.go(ParticipantsRoute(e.id))),
                T(
                  e.maxParticipants == null
                      ? tr('No limit on participants')
                      : '${e.participantsCount} ${tr('going')} · ${e.spotsLeft} ${tr('spots left')}',
                  12,
                  Z.navy,
                  w: semiBold,
                ),
                if (isHost && (e.pendingRequests > 0 || pending > 0)) Tag('$pending ${tr(pending == 1 ? 'request waiting' : 'requests waiting')}', bg: blush, fg: Z.coralDeep),
                if (approved.isNotEmpty)
                  ZCard([
                    for (final p in approved.take(6))
                      Bx(
                        minH: 44,
                        onTap: () => Nav.go(ProfileRoute(p.user.id)),
                        child: Rw([
                          Avatar(p.user, 30),
                          Expanded(child: Col([T(p.user.displayName, 12, Z.navy, w: semiBold), T('@${p.user.username}', 12, Z.secondary)])),
                          const Svg('s09/check'),
                        ], gap: 10, fill: true),
                      ),
                  ], pad: 8, gap: 0),
              ], gap: 14, fill: true),
            ),
          ], fill: true),
        ),
      ),
      // Khu vực thao tác
      ColoredBox(
        color: Z.white,
        child: Col([
          const ZDivider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Col(_actions(e, isHost, active), gap: 8, fill: true),
          ),
          const NavBarSpace(),
        ], fill: true),
      ),
    ], fill: true, max: true);
  }

  List<Widget> _actions(Event e, bool isHost, bool active) {
    void openChat() => Nav.go(ConversationRoute(e.conversationId!, e.title, eventId: e.id));
    if (isHost) {
      return [
        if (e.conversationId != null) SecondaryButton(tr('Open event chat'), openChat, icon: 's09/message_circle'),
        if (active) SecondaryButton(tr('Edit event'), () => Nav.go(EventEditorRoute(id: e.id, live: e.isLive)), icon: 's11/pencil'),
      ];
    }
    return switch (e.myStatus) {
      'PENDING' => [
          const T('Request sent · waiting for the host', 12, Z.secondary),
          SecondaryButton(tr('Cancel request'), () => _run(vm.withdraw, 'Request cancelled'), color: Z.coral),
        ],
      'APPROVED' => [
          if (e.conversationId != null) PrimaryButton(tr('Open event chat'), openChat, icon: 's09/message_circle'),
          SecondaryButton(tr('Leave event'), () async {
            if (await showConfirm(tr('Leave this event?'), tr('Your seat will be released and the host notified.'), tr('Leave'))) {
              _run(vm.withdraw, 'You left the event');
            }
          }, color: Z.coral),
        ],
      'REJECTED' => [const T('The host declined your request.', 13, Z.secondary)],
      'KICKED' => [const T('You were removed from this event.', 13, Z.secondary)],
      _ when !active => [PrimaryButton(tr(e.status == 'FULL' ? 'Event is full' : 'Event has ended'), () {}, enabled: false)],
      _ => [
          PrimaryButton(tr('Join Event / RSVP'), () => _run(vm.join, 'Request sent! The host has been notified.'),
              enabled: e.status == 'OPEN', loading: vm.busy, icon: 's09/calendar_plus'),
        ],
    };
  }

  /// Menu ⋯ của người tổ chức. Huỷ sự kiện nằm ở đây, tách khỏi các nút hay dùng để không bấm nhầm.
  void _hostMenu(Event e) => showSheet<void>((context, _) => Col([
        SettingRow(tr('Edit event'), icon: 's11/pencil', onTap: () {
          closeSheet(context);
          Nav.go(EventEditorRoute(id: e.id, live: e.isLive));
        }),
        SettingRow(tr('Cancel event'), icon: 'cshop/trash_2', danger: true, onTap: () {
          closeSheet(context);
          _confirmCancel();
        }),
      ], fill: true));

  Future<void> _confirmCancel() async {
    var reason = '';
    final ok = await showConfirm(
      tr('Cancel this event?'),
      tr("Members will be notified. This can't be undone."),
      tr('Cancel event'),
      content: Field('', (v) => reason = v, 'Reason (optional)', maxLength: 300),
    );
    if (!ok) return;
    _run(() => vm.cancel(reason), 'Event cancelled');
  }
}
