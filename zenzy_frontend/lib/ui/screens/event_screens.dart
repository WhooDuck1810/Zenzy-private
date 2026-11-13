import 'dart:async';

import 'package:flutter/material.dart' show TimeOfDay, showDatePicker, showTimePicker;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/realtime.dart';
import '../../data/session.dart';
import '../components.dart';
import '../design/bottom_nav.dart';
import '../design/design.dart';
import '../geo_map.dart';
import '../i18n.dart';
import '../nav.dart';
import '../state.dart';
import '../time.dart';
import 'map_screens.dart';
import 'shop_screens.dart' show showReport;

const eventTypes = [('EVENT', 'Event'), ('SPORTS', 'Sports'), ('STUDY', 'Study'), ('OTHER', 'Other')];

String typeLabel(String type) => tr(eventTypes.where((t) => t.$1 == type).firstOrNull?.$2 ?? type);

class StatusChip extends StatelessWidget {
  const StatusChip(this.e, {super.key});
  final Event e;
  @override
  Widget build(BuildContext context) => switch (e) {
        Event(status: 'CANCELLED') => Tag(tr('Cancelled'), bg: blush, fg: Z.coral),
        Event(status: 'ENDED') => Tag(tr('Ended'), bg: Z.line, fg: Z.secondary),
        Event(status: 'FULL') => Tag(tr('Full'), bg: peach, fg: orange),
        Event(status: 'HIDDEN') => Tag(tr('Hidden while under review'), bg: blush, fg: Z.coral),
        Event(isLive: true) => const Tag('LIVE', bg: Z.coral, fg: Z.white),
        _ => Tag(tr('Upcoming')),
      };
}

/// UC-08 chi tiết sự kiện, kèm UC-09 tham gia, UC-10 huỷ/rời và công cụ của người tổ chức (UC-11).
class EventDetailPage extends StatefulWidget {
  const EventDetailPage({super.key, required this.id});
  final String id;
  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  late final vm = LoadVM<Event>(() async => online(await app.events.detail(widget.id)));
  late final partsVm = LoadVM<List<Participant>>(() async => online(await app.events.participants(widget.id)));
  StreamSubscription<RtEvent>? _sub;
  bool busy = false;
  String joinKey = Api.newKey();

  @override
  void initState() {
    super.initState();
    _sub = app.realtime.events.listen((e) {
      if (e is EventChanged && e.eventId == widget.id) {
        vm.reload(silent: true);
        partsVm.reload(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    vm.dispose();
    partsVm.dispose();
    super.dispose();
  }

  Future<void> _act(Future<void> Function() block) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await block();
      vm.reload(silent: true);
      partsVm.reload(silent: true);
    } catch (e) {
      toast(errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([vm, partsVm]),
        builder: (context, _) => Screen(
          child: switch (vm.state) {
            Loading() => const Col([TopBar('Event', onBack: Nav.back), SkeletonList(rows: 3)], fill: true),
            Failed(:final error) => Col([const TopBar('Event', onBack: Nav.back), ErrorState(errorText(error), vm.reload)], fill: true),
            Ready(:final value) => _body(value),
          },
        ),
      );

  Widget _body(Event e) {
    final isHost = e.myStatus == 'HOST';
    final parts = partsVm.value ?? const <Participant>[];
    final approved = parts.where((p) => p.status == 'APPROVED').toList();
    final pending = parts.where((p) => p.status == 'PENDING').length;
    final active = e.status == 'OPEN' || e.status == 'FULL';
    return Col([
      Expanded(
        child: SingleChildScrollView(
          child: Col([
            Bx(
              w: double.infinity,
              h: 170,
              bg: e.isLive ? Z.coral : Z.purple,
              child: Stack(children: [
                Col([
                  const StatusBarSpace(darkIcons: false),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Rw([
                      const IconBtn('s09/back', 'Back', Nav.back, bg: Z.white),
                      if (!isHost) IconBtn('s10/ellipsis', 'Report', () => showReport('EVENT', e.id), bg: Z.white),
                    ], fill: true, main: MainAxisAlignment.spaceBetween),
                  ),
                ], fill: true),
                Center(
                  child: Bx(w: 64, h: 64, circle: true, bg: alpha(Z.white, 0.2), align: Alignment.center, child: Svg(eventIcon(e), w: 30, h: 30, tint: Z.white)),
                ),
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
                        T('${Time.clock(e.startTime)} – ${Time.clock(e.endTime)}', 11, Z.purple),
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
                        T('${Time.distance(eventAt(e).distanceTo(app.center))} ${tr('away')} · ${tr('View on map')}', 11, Z.secondary),
                      ], gap: 3),
                    ),
                    Bx(
                      minH: 44,
                      align: Alignment.center,
                      // Trình duyệt không hiểu `geo:`, nên bản web mở Google Maps.
                      onTap: () => launchUrl(Uri.parse(kIsWeb
                          ? 'https://www.google.com/maps/dir/?api=1&destination=${e.latitude},${e.longitude}'
                          : 'geo:${e.latitude},${e.longitude}?q=${e.latitude},${e.longitude}')),
                      child: const T('Directions', 11, Z.coral, w: semiBold),
                    ),
                  ], gap: 10, fill: true),
                ),
                if (e.host != null)
                  Bx(
                    onTap: () => Nav.go(ProfileRoute(e.host!.id)),
                    child: Rw([
                      Avatar(e.host, 40),
                      Expanded(
                        child: Col([const T('Organized by', 10, Z.secondary), T(isHost ? tr('You') : e.host!.displayName, 13, Z.navy, w: semiBold)], gap: 2),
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
                if (isHost && (e.pendingRequests > 0 || pending > 0)) Tag('$pending ${tr('requests waiting')}', bg: blush, fg: Z.coral),
                if (approved.isNotEmpty)
                  ZCard([
                    for (final p in approved.take(6))
                      Bx(
                        minH: 44,
                        onTap: () => Nav.go(ProfileRoute(p.user.id)),
                        child: Rw([
                          Avatar(p.user, 30),
                          Expanded(child: Col([T(p.user.displayName, 12, Z.navy, w: semiBold), T('@${p.user.username}', 10, Z.secondary)])),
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
        if (active)
          Rw([
            Expanded(child: SecondaryButton(tr('Edit'), () => Nav.go(EventEditorRoute(id: e.id, live: e.isLive)))),
            Expanded(child: SecondaryButton(tr('Cancel event'), () => _confirmCancel(e), color: Z.coral)),
          ], gap: 8, fill: true),
      ];
    }
    return switch (e.myStatus) {
      'PENDING' => [
          const T('Request sent · waiting for the host', 12, Z.secondary),
          SecondaryButton(tr('Cancel request'), () => _act(() async {
                await app.events.withdraw(e.id);
                toast(tr('Request cancelled'));
              }), color: Z.coral),
        ],
      'APPROVED' => [
          if (e.conversationId != null) PrimaryButton(tr('Open event chat'), openChat, icon: 's09/message_circle'),
          SecondaryButton(tr('Leave event'), () async {
            if (await showConfirm(tr('Leave this event?'), tr('Your seat will be released and the host notified.'), tr('Leave'))) {
              _act(() async {
                await app.events.withdraw(e.id);
                toast(tr('You left the event'));
              });
            }
          }, color: Z.coral),
        ],
      'REJECTED' => [const T('The host declined your request.', 13, Z.secondary)],
      'KICKED' => [const T('You were removed from this event.', 13, Z.secondary)],
      _ when !active => [PrimaryButton(tr(e.status == 'FULL' ? 'Event is full' : 'Event has ended'), () {}, enabled: false)],
      _ => [
          PrimaryButton(tr('Join Event / RSVP'), () => _act(() async {
                await app.events.join(e.id, joinKey);
                joinKey = Api.newKey();
                toast(tr('Request sent! The host has been notified.'));
              }), enabled: e.status == 'OPEN', loading: busy, icon: 's09/calendar_plus'),
        ],
    };
  }

  Future<void> _confirmCancel(Event e) async {
    var reason = '';
    final ok = await showConfirm(
      tr('Cancel this event?'),
      tr("Members will be notified. This can't be undone."),
      tr('Cancel event'),
      content: Field('', (v) => reason = v, 'Reason (optional)', maxLength: 300),
    );
    if (!ok) return;
    _act(() async {
      await app.events.cancel(e.id, reason.trim().isEmpty ? null : reason.trim());
      toast(tr('Event cancelled'));
    });
  }
}

/// Người tổ chức xem yêu cầu và thành viên (UC-11: duyệt, từ chối, mời ra).
class ParticipantsPage extends StatefulWidget {
  const ParticipantsPage({super.key, required this.eventId});
  final String eventId;
  @override
  State<ParticipantsPage> createState() => _ParticipantsPageState();
}

class _ParticipantsPageState extends State<ParticipantsPage> {
  late final vm = LoadVM<List<Participant>>(() async => online(await app.events.participants(widget.eventId)));
  int tab = 0;

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _act(Future<void> Function() block) async {
    try {
      await block();
      vm.reload(silent: true);
    } catch (e) {
      toast(errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: Col([
            const TopBar('Participants', onBack: Nav.back),
            Tabs([tr('Requests'), tr('Members'), tr('History')], tab, (i) => setState(() => tab = i)),
            Expanded(
              child: switch (vm.state) {
                Loading() => const SkeletonList(),
                Failed(:final error) => ErrorState(errorText(error), vm.reload),
                Ready(:final value) => () {
                    final list = value.where((p) => switch (tab) {
                          0 => p.status == 'PENDING',
                          1 => p.status == 'APPROVED',
                          _ => p.status != 'PENDING' && p.status != 'APPROVED',
                        }).toList();
                    if (list.isEmpty) {
                      return SingleChildScrollView(
                        child: EmptyState(
                          tab == 0 ? 'No requests yet' : 'Nobody here yet',
                          tr(tab == 0 ? 'People who want to join will appear here.' : 'Approved members will appear here.'),
                          icon: 's03/users',
                        ),
                      );
                    }
                    return ListView(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8), children: [
                      for (final p in list) ...[
                        Bx(
                          w: double.infinity,
                          r: 16,
                          bg: Z.white,
                          border: Z.line,
                          pad: const EdgeInsets.all(12),
                          child: Rw([
                            Avatar(p.user, 40, onTap: () => Nav.go(ProfileRoute(p.user.id))),
                            Expanded(
                              child: Col([
                                T(p.user.displayName, 14, Z.navy, w: bold),
                                T(tab == 2 ? tr(p.status[0] + p.status.substring(1).toLowerCase()) : '@${p.user.username} · ${Time.ago(p.requestedAt)}',
                                    11, Z.secondary),
                              ]),
                            ),
                            if (tab == 0) ...[
                              Pill(tr('Decline'), () => _act(() => app.events.decide(widget.eventId, p.requestId, false)), filled: false),
                              Pill(tr('Approve'), () => _act(() => app.events.decide(widget.eventId, p.requestId, true))),
                            ],
                            if (tab == 1)
                              Pill(tr('Remove'), () async {
                                if (await showConfirm(tr('Remove member?'), "${p.user.displayName} ${tr("will be removed and can't request again.")}", tr('Remove'))) {
                                  _act(() => app.events.kick(widget.eventId, p.user.id));
                                }
                              }, filled: false),
                          ], gap: 10, fill: true),
                        ),
                        gap(8),
                      ],
                    ]);
                  }(),
              },
            ),
          ], fill: true, max: true),
        ),
      );
}

/// Tạo hoặc sửa sự kiện / live pin (UC-11, SEQ-03). Idempotency key giữ nguyên qua các lần thử lại.
class EventEditorPage extends StatefulWidget {
  const EventEditorPage({super.key, this.id, this.live = true});
  final String? id;
  final bool live;
  @override
  State<EventEditorPage> createState() => _EventEditorPageState();
}

class _EventEditorPageState extends State<EventEditorPage> {
  bool get editing => widget.id != null;
  late bool live = widget.live;
  String title = '', desc = '', place = '', max = '';
  int type = 0;
  bool everyone = true;
  int durationH = 1;
  late DateTime start = _tomorrowAt(17, 0);
  late DateTime end = _tomorrowAt(18, 30);
  LatLon at = app.center;
  String key = Api.newKey();
  String? error;
  bool busy = false;

  static DateTime _tomorrowAt(int h, int m) {
    final t = DateTime.now().add(const Duration(days: 1));
    return DateTime(t.year, t.month, t.day, h, m);
  }

  @override
  void initState() {
    super.initState();
    if (editing) {
      app.events.detail(widget.id!).then((e) {
        if (!mounted) return;
        setState(() {
          title = e.title;
          desc = e.description;
          place = e.placeName;
          type = eventTypes.indexWhere((t) => t.$1 == e.type).clamp(0, 3);
          everyone = e.audience == 'EVERYONE';
          max = e.maxParticipants?.toString() ?? '';
          live = e.isLive;
          at = eventAt(e);
          start = Time.parse(e.startTime) ?? start;
          end = Time.parse(e.endTime) ?? end;
        });
      }, onError: (_) {});
    }
  }

  Future<void> _pick(DateTime current, ValueChanged<DateTime> onPicked) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: current.isBefore(now) ? now : current,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (t == null) return;
    onPicked(DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _submit() async {
    setState(() {
      error = null;
      busy = true;
    });
    final maxValue = int.tryParse(max);
    final fields = <String, dynamic>{
      'title': title.trim(),
      'type': eventTypes[type].$1,
      'description': desc.trim(),
      'place_name': place.trim(),
      'latitude': at.latitude,
      'longitude': at.longitude,
      'audience': everyone ? 'EVERYONE' : 'CLOSE_FRIENDS',
      'max_participants': maxValue,
      if (live && !editing) 'end_time': Time.inHours(durationH.toDouble()),
      if (!live) 'start_time': Time.toIso(start),
      if (!live) 'end_time': Time.toIso(end),
    };
    try {
      final saved = editing ? await app.events.update(widget.id!, fields) : await app.events.create(fields, key);
      key = Api.newKey();
      Nav.replace(EventDetailRoute(saved.id));
    } catch (e) {
      // Dữ liệu đã nhập được giữ lại để thử lại (UC-11).
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titleOk = title.trim().length >= 3 && title.trim().length <= 80;
    final maxValue = int.tryParse(max);
    final maxOk = max.isEmpty || (maxValue != null && maxValue >= 1 && maxValue <= 1000);
    final timesOk = live || end.isAfter(start);
    Widget timeBox(String label, DateTime v, bool bad, ValueChanged<DateTime> set) => Expanded(
          child: Col([
            T(label, 13, Z.navy, w: bold),
            Bx(
              w: double.infinity,
              minH: 52,
              r: 16,
              bg: Z.white,
              border: bad ? Z.coral : Z.lavender,
              pad: const EdgeInsets.symmetric(horizontal: 12),
              align: Alignment.centerLeft,
              onTap: () => _pick(v, (t) => setState(() => set(t))),
              child: T(Time.formatLocal(v), 13, Z.navy),
            ),
          ], gap: 6),
        );

    return Screen(
      bg: Z.white,
      child: ImePadding(
        child: Col([
          TopBar(editing ? 'Edit event' : (live ? 'Create Live Pin' : 'Create event'), onBack: Nav.back),
          PageBody([
            if (!editing) Segmented([tr('Live now'), tr('Scheduled')], live ? 0 : 1, (i) => setState(() => live = i == 0)),
            Segmented([for (final t in eventTypes) tr(t.$2)], type, (i) => setState(() => type = i)),
            Field(title, (v) => setState(() => title = v), 'Give your pin a title',
                label: tr('Title'), maxLength: 80, error: title.isNotEmpty && !titleOk ? tr('3 to 80 characters') : null),
            Field(desc, (v) => desc = v, "What's happening? Who should come?", label: tr('Description'), singleLine: false, minHeight: 96, maxLength: 1000),
            Col([
              const T('Location', 13, Z.navy, w: bold),
              Bx(
                w: double.infinity,
                minH: 52,
                r: 16,
                bg: Z.white,
                border: Z.lavender,
                pad: const EdgeInsets.symmetric(horizontal: 16),
                onTap: () async {
                  final p = await pickPlace(at);
                  if (p != null) setState(() => at = p);
                },
                child: Rw([
                  const Svg('s14/map_pin'),
                  Expanded(child: T('${at.latitude.toStringAsFixed(5)}, ${at.longitude.toStringAsFixed(5)}', 14, Z.navy)),
                  const T('Change', 12, Z.coral, w: bold),
                ], gap: 10, fill: true),
              ),
              Field(place, (v) => place = v, 'Place name (e.g. Riverside Courts)', maxLength: 120),
            ], gap: 6, fill: true),
            if (live)
              Col([
                const T('Live for', 13, Z.navy, w: bold),
                Segmented(const ['1 h', '2 h', '4 h', '8 h'], const [1, 2, 4, 8].indexOf(durationH).clamp(0, 3),
                    (i) => setState(() => durationH = const [1, 2, 4, 8][i])),
              ], gap: 6, fill: true)
            else ...[
              Rw([
                timeBox(tr('Starts'), start, false, (t) => start = t),
                timeBox(tr('Ends'), end, !timesOk, (t) => end = t),
              ], gap: 10, fill: true, cross: CrossAxisAlignment.start),
              if (!timesOk) const T('The end must be after the start.', 12, Z.coral),
            ],
            Field(max, (v) => setState(() => max = v), 'No limit',
                label: tr('Maximum participants'), keyboard: TextInputType.number, digitsOnly: true, maxLength: 4,
                error: maxOk ? null : tr('Between 1 and 1000')),
            Col([
              const T('Who can see it', 13, Z.navy, w: bold),
              Segmented([tr('Everyone nearby'), tr('Close Friends')], everyone ? 0 : 1, (i) => setState(() => everyone = i == 0)),
            ], gap: 6, fill: true),
          ]),
          ColoredBox(
            color: Z.white,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Col([
                if (error != null) T(error!, 13, Z.coral, w: semiBold),
                PrimaryButton(editing ? tr('Save changes') : tr('Post to Map'), _submit, enabled: titleOk && maxOk && timesOk, loading: busy),
                const NavBarSpace(),
              ], gap: 8, fill: true),
            ),
          ),
        ], fill: true, max: true),
      ),
    );
  }
}

/// Bản đồ toàn màn hình để chọn một điểm: ghim đứng giữa, bản đồ di chuyển bên dưới.
Future<LatLon?> pickPlace(LatLon initial) =>
    Nav.key.currentState!.push<LatLon>(PageRouteBuilder<LatLon>(pageBuilder: (_, _, _) => _PlacePicker(initial)));

class _PlacePicker extends StatefulWidget {
  const _PlacePicker(this.initial);
  final LatLon initial;
  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  late LatLon center = widget.initial;
  final camera = MapCamera();
  bool hasPermission = false;

  @override
  void initState() {
    super.initState();
    app.hasLocationPermission().then((ok) => mounted ? setState(() => hasPermission = ok) : null);
  }

  @override
  void dispose() {
    camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Screen(
        bg: Z.white,
        child: Stack(children: [
          Positioned.fill(
            child: GeoMap(
              pins: const [],
              start: widget.initial,
              camera: camera,
              showMyLocation: hasPermission,
              zoom: 16.5,
              attributionBottom: 120 + MediaQuery.paddingOf(context).bottom,
              onIdle: (c) => center = c,
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: Bx(
                w: 44,
                h: 44,
                circle: true,
                bg: Z.coral,
                shadow: zShadow(const Color(0x332F3C7E), 8, 4),
                align: Alignment.center,
                child: const Svg('s14/map_pin_plus', tint: Z.white),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Col([
              const StatusBarSpace(),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Rw([
                  IconBtn('s07/arrow_left', 'Back', () => Navigator.of(context).pop(), bg: Z.white),
                  const Bx(r: 12, bg: Z.white, pad: EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: T('Move the map to place the pin', 13, Z.navy, w: semiBold)),
                ], gap: 8),
              ),
            ], fill: true),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Bx(
              bg: Z.white,
              pad: const EdgeInsets.all(20),
              child: Col([
                Rw([
                  Expanded(child: SecondaryButton(tr('My location'), camera.followMe, enabled: app.position.value != null)),
                  Expanded(child: PrimaryButton(tr('Use this place'), () => Navigator.of(context).pop(center))),
                ], gap: 10, fill: true),
                const NavBarSpace(),
              ], fill: true),
            ),
          ),
        ]),
      );
}

/// UC-10 / UC-11: sự kiện người dùng tổ chức hoặc đã tham gia.
class MyEventsPage extends StatefulWidget {
  const MyEventsPage({super.key});
  @override
  State<MyEventsPage> createState() => _MyEventsPageState();
}

class _MyEventsPageState extends State<MyEventsPage> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Load<MyEvents>(
        loader: app.events.mine,
        builder: (context, vm) => Screen(
          child: Stack(children: [
            Col([
              const TopBar('My events', onBack: Nav.back),
              Tabs([tr('Hosting'), tr('Joined')], tab, (i) => setState(() => tab = i)),
              Expanded(
                child: switch (vm.state) {
                  Loading() => const SkeletonList(),
                  Failed(:final error) => ErrorState(errorText(error), vm.reload),
                  Ready(:final value, :final offline) => () {
                      final list = tab == 0 ? value.hosted : value.joined;
                      return Col([
                        OfflineBanner(offline, onRetry: vm.reload),
                        Expanded(
                          child: list.isEmpty
                              ? SingleChildScrollView(
                                  child: EmptyState(
                                    tab == 0 ? 'No events yet' : 'Nothing joined yet',
                                    tr(tab == 0
                                        ? 'Create a live pin or schedule an event for your neighbourhood.'
                                        : 'Find events on the map and request to join.'),
                                    action: tab == 0 ? tr('Create event') : tr('Open map'),
                                    icon: 's03/calendar_check',
                                    onAction: () => tab == 0 ? Nav.go(const EventEditorRoute(live: false)) : Nav.tab(ZTab.map),
                                  ),
                                )
                              : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 96), children: [
                                  for (final e in list) ...[EventRow(e, () => Nav.go(EventDetailRoute(e.id))), gap(10)],
                                ]),
                        ),
                      ], fill: true, max: true);
                    }(),
                },
              ),
            ], fill: true, max: true),
            Fab(() => Nav.go(const EventEditorRoute(live: true)), 'Create event'),
          ]),
        ),
      );
}

class EventRow extends StatelessWidget {
  const EventRow(this.e, this.onTap, {super.key});
  final Event e;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        r: 16,
        bg: Z.white,
        border: Z.line,
        pad: const EdgeInsets.all(12),
        onTap: onTap,
        child: Rw([
          Bx(w: 44, h: 44, circle: true, bg: e.isLive ? Z.coral : Z.purple, align: Alignment.center, child: Svg(eventIcon(e), w: 20, h: 20, tint: Z.white)),
          Expanded(
            child: Col([
              T(e.title, 14, Z.navy, w: bold, maxLines: 1),
              T(Time.range(e.startTime, e.endTime), 11, Z.secondary, maxLines: 1),
              Wrap(spacing: 6, runSpacing: 4, children: [
                StatusChip(e),
                if (e.pendingRequests > 0) Tag('${e.pendingRequests} ${tr('requests')}', bg: blush, fg: Z.coral),
                if (e.myStatus == 'PENDING') Tag(tr('Pending'), bg: peach, fg: orange),
              ]),
            ], gap: 3),
          ),
        ], gap: 12, fill: true),
      );
}
