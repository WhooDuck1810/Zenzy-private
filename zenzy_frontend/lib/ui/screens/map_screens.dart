import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/realtime.dart';
import '../../data/session.dart';
import '../components.dart';
import '../design/bottom_nav.dart';
import '../design/design.dart';
import '../design/nearby_design.dart';
import '../geo_map.dart';
import '../i18n.dart';
import '../nav.dart';
import '../shell.dart';
import '../state.dart';
import '../time.dart';

/// Đặt bởi Tìm kiếm / chi tiết: bản đồ căn vào điểm này khi hiện lại (UC-04 bước 4).
final mapFocus = ValueNotifier<LatLon?>(null);

/// Mở bản đồ và căn vào [p].
void showOnMap(LatLon p) {
  mapFocus.value = p;
  Nav.tab(ZTab.map);
}

String eventIcon(Event e) => switch (e.type) {
      'SPORTS' => 'flow/basketball',
      'STUDY' => 's10/calendar',
      _ => e.isLive ? 'flow/pin_fire' : 's03/calendar_check',
    };

LatLon eventAt(Event e) => LatLon(e.latitude, e.longitude);

/// Xin quyền vị trí; mở cài đặt nếu người dùng đã từ chối hẳn.
Future<bool> askLocation() => app.requestLocationPermission();

class _FriendMarker extends StatelessWidget {
  const _FriendMarker(this.f, this.onTap);
  final FriendLocation f;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: f.user.displayName,
        child: Bx(
          onTap: onTap,
          child: Col([
            Bx(
              w: 50,
              h: 50,
              circle: true,
              bg: Z.white,
              border: Z.coral,
              bw: 3,
              shadow: zShadow(const Color(0x262F3C7E), 9, 6),
              align: Alignment.center,
              child: Avatar(f.user, 40),
            ),
            Transform.translate(
              offset: const Offset(0, -4),
              child: Bx(
                r: 10,
                bg: Z.white,
                pad: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: T(f.user.displayName.split(' ').first, 10, Z.navy, w: semiBold, maxLines: 1),
              ),
            ),
          ], cross: CrossAxisAlignment.center),
        ),
      );
}

class _PlaceMarker extends StatelessWidget {
  const _PlaceMarker(this.icon, this.bg, this.label, this.badge, this.onTap);
  final String icon;
  final Color bg;
  final String label;
  final String? badge;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Bx(
          onTap: onTap,
          pad: const EdgeInsets.only(top: 8, right: 12),
          child: Col([
            Stack(clipBehavior: Clip.none, children: [
              Bx(
                w: 44,
                h: 44,
                circle: true,
                bg: bg,
                border: Z.white,
                bw: 2,
                shadow: zShadow(const Color(0x262F3C7E), 9, 6),
                align: Alignment.center,
                child: Svg(icon, w: 20, h: 20, tint: Z.white),
              ),
              if (badge != null)
                Positioned(
                  right: -10,
                  top: -6,
                  child: Bx(
                    r: 8,
                    bg: const Color(0xFFFFB020),
                    border: Z.white,
                    bw: 1.5,
                    pad: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    child: T(badge!, 9, Z.navy, w: extraBold),
                  ),
                ),
            ]),
            Bx(w: 10, h: 6, br: const BorderRadius.vertical(bottom: Radius.circular(5)), bg: bg),
          ], cross: CrossAxisAlignment.center),
        ),
      );
}

sealed class _Selected {}

class _SelFriend extends _Selected {
  _SelFriend(this.f);
  final FriendLocation f;
}

class _SelEvent extends _Selected {
  _SelEvent(this.e);
  final Event e;
}

class _SelShop extends _Selected {
  _SelShop(this.s);
  final Shop s;
}

/// UC-03: bản đồ thời gian thực của bạn bè, sự kiện và cửa hàng trong 5 km.
class HomeMapPage extends StatefulWidget {
  const HomeMapPage({super.key});
  @override
  State<HomeMapPage> createState() => _HomeMapPageState();
}

class _HomeMapPageState extends State<HomeMapPage> {
  Ui<Nearby> state = const Loading();
  LatLon center = app.center;
  final camera = MapCamera();
  bool showFriends = true, showEvents = true, showShops = true;
  _Selected? selected;
  bool hasPermission = false, permissionDenied = false, gpsOn = true, centeredOnMe = false;
  Timer? _debounce, _fallback;
  StreamSubscription<RtEvent>? _sub;
  late final AppLifecycleListener _life;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _load(center);
    _sub = app.realtime.events.listen(_onRealtime);
    // REST dự phòng khi socket mất (spec 4.2), cùng nhịp với cập nhật vị trí.
    _fallback = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!app.realtime.connected.value) _load(center, silent: true);
    });
    _life = AppLifecycleListener(onResume: _checkLocation);
    _checkLocation();
    mapFocus.addListener(_focus);
    app.position.addListener(_onPosition);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _fallback?.cancel();
    _sub?.cancel();
    _life.dispose();
    mapFocus.removeListener(_focus);
    app.position.removeListener(_onPosition);
    camera.dispose();
    super.dispose();
  }

  Future<void> _checkLocation() async {
    final ok = await app.hasLocationPermission();
    final gps = await app.gpsEnabled();
    if (ok) await app.startLocation();
    if (mounted) {
      setState(() {
      hasPermission = ok;
      gpsOn = gps;
    });
    }
  }

  void _focus() {
    final p = mapFocus.value;
    if (p == null) return;
    camera.moveTo(p);
    centeredOnMe = true;
    mapFocus.value = null;
  }

  void _onPosition() {
    final p = app.position.value;
    if (p != null && !centeredOnMe) {
      centeredOnMe = true;
      camera.moveTo(p, 15);
    }
  }

  void _onRealtime(RtEvent e) {
    final s = state;
    if (s is! Ready<Nearby>) return;
    final cur = s.value;
    switch (e) {
      case LocationUpdate():
        if (cur.friends.any((f) => f.user.id == e.userId)) {
          _set(cur.copyWith(friends: [
            for (final f in cur.friends) f.user.id == e.userId ? f.moved(e.latitude, e.longitude, e.updatedAt) : f,
          ]));
        } else {
          _load(center, silent: true); // bạn mới xuất hiện: tải lại để có hồ sơ
        }
      case LocationHide():
        _set(cur.copyWith(friends: cur.friends.where((f) => f.user.id != e.userId).toList()));
      case EventChanged():
        _load(center, silent: true);
      default:
    }
  }

  void _set(Nearby n) {
    final s = state;
    setState(() => state = Ready(n, offline: s is Ready<Nearby> && s.offline));
  }

  void _load(LatLon at, {bool silent = false}) {
    center = at;
    _debounce?.cancel();
    if (!silent && state is! Ready<Nearby>) setState(() => state = const Loading());
    _debounce = Timer(Duration(milliseconds: silent ? 0 : 250), () async {
      final gen = ++_gen;
      try {
        final f = await app.map.nearby(at.latitude, at.longitude);
        if (!mounted || gen != _gen) return;
        app.offline.value = f.offline;
        setState(() => state = Ready(f.value, offline: f.offline));
      } catch (e) {
        if (!mounted || gen != _gen) return;
        if (e is OfflineException) app.offline.value = true;
        if (state is! Ready<Nearby>) setState(() => state = Failed(e));
      }
    });
  }

  Future<void> _askLocation() async {
    final ok = await askLocation();
    if (!mounted) return;
    setState(() {
      hasPermission = ok;
      permissionDenied = !ok;
    });
    if (ok) camera.followMe();
  }

  @override
  Widget build(BuildContext context) {
    final s = state;
    final data = s is Ready<Nearby> ? s.value : null;
    final offline = s is Ready<Nearby> && s.offline;
    final pins = <GeoPin>[
      if (data != null && showShops)
        for (final sh in data.shops)
          GeoPin('s${sh.id}', LatLon(sh.latitude, sh.longitude),
              _PlaceMarker('shop/store', Z.navy, sh.name, sh.hasActiveDeal ? (sh.activeDeal?.discount ?? tr('Deal')) : null,
                  () => setState(() => selected = _SelShop(sh)))),
      if (data != null && showEvents)
        for (final e in data.events)
          GeoPin('e${e.id}', eventAt(e),
              _PlaceMarker(eventIcon(e), e.isLive ? Z.coral : Z.purple, e.title, e.isLive ? 'LIVE' : null, () => setState(() => selected = _SelEvent(e)))),
      if (data != null && showFriends)
        for (final f in data.friends)
          GeoPin('f${f.user.id}', LatLon(f.latitude, f.longitude), _FriendMarker(f, () => setState(() => selected = _SelFriend(f)))),
    ];

    return Watch([app.privacy], builder: (context) {
      final privacy = app.privacy.value;
      final navHeight = 64 + MediaQuery.paddingOf(context).bottom;
      return Screen(
        bg: const Color(0xFFE4E9F2),
        child: Stack(children: [
          Positioned.fill(
            child: GeoMap(
              pins: pins,
              start: app.center,
              camera: camera,
              showMyLocation: hasPermission,
              attributionBottom: navHeight + 100,
              onIdle: (c) => _load(c),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Col([
              const StatusBarSpace(),
              OfflineAware(offline, () => _load(app.center)),
              Bx(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                w: double.infinity,
                h: 54,
                circle: true,
                bg: Z.white,
                shadow: zShadow(const Color(0x1F000000), 8, 6),
                pad: const EdgeInsets.only(left: 16, right: 4),
                child: Rw([
                  Expanded(
                    child: Bx(
                      h: 54,
                      onTap: () => Nav.go(const SearchRoute()),
                      child: const Rw([Svg('s03/search'), Expanded(child: T('Search places, events, friends...', 14, Z.secondary, maxLines: 1))],
                          gap: 12, fill: true),
                    ),
                  ),
                  IconBtn('s03/users', 'Nearby friends', () => Nav.go(const NearbyRoute()), tint: Z.purple),
                  IconBtn('s03/sliders_horizontal', 'Location privacy', () => Nav.go(const PrivacyRoute()), badge: privacy.ghostMode),
                ], gap: 8, fill: true),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 12),
                child: Rw([
                  MapChip('s03/users', tr('Friends'), showFriends, () => setState(() => showFriends = !showFriends)),
                  MapChip('s03/calendar_check', tr('Events'), showEvents, () => setState(() => showEvents = !showEvents)),
                  MapChip('s03/store', tr('Shops'), showShops, () => setState(() => showShops = !showShops)),
                ], gap: 8),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 10),
                child: Rw([const GhostIndicator(), if (s is Loading<Nearby>) Tag(tr('Loading nearby…'), bg: Z.white, fg: Z.secondary)], gap: 8),
              ),
            ], fill: true),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Col([
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16, bottom: 12),
                  child: LocateButton(onTap: hasPermission ? camera.followMe : _askLocation),
                ),
              ),
              ?_bottomCard(data, privacy),
              gap(12),
              const ZenzyBottomNav(ZTab.map, onTab: Nav.tab, onAdd: showCreateChooser),
            ], fill: true),
          ),
        ]),
      );
    });
  }

  Widget? _bottomCard(Nearby? data, Privacy privacy) {
    final sel = selected;
    if (sel != null) return _SelectionCard(sel, data, () => setState(() => selected = null));
    if (!hasPermission) {
      return _InfoCard(
        's04/locate_fixed',
        permissionDenied ? tr('Location is off for Zenzy') : tr("See who's around you"),
        permissionDenied
            ? tr('The map works without your marker. Turn on location in Settings to show yourself.')
            : tr('Zenzy uses your location only while the app is open, to show friends and events near you.'),
        permissionDenied ? tr('Open settings') : tr('Allow location'),
        () => permissionDenied ? Geolocator.openAppSettings() : _askLocation(),
      );
    }
    if (!gpsOn) {
      return _InfoCard('s04/locate_fixed', tr('GPS is off'), tr('Turn on location services so friends can find you.'), tr('Turn on'),
          () => Geolocator.openLocationSettings());
    }
    if (!privacy.sharingEnabled && !privacy.ghostMode) {
      return _InfoCard("s03/users", tr("You're not sharing your location"), tr('Choose who can see you and for how long.'), tr('Share'),
          () => Nav.go(const PrivacyRoute()));
    }
    if (data != null && data.friends.isEmpty && showFriends && !data.events.any((e) => e.isLive)) {
      return _InfoCard('s03/users', tr('No friends on the map yet'), tr('Add friends to see them here when they share their location.'),
          tr('Add friends'), () => Nav.go(const FriendsRoute(2)));
    }
    if (data != null) {
      final live = data.events.where((e) => e.isLive).toList()
        ..sort((a, b) => eventAt(a).distanceTo(app.center).compareTo(eventAt(b).distanceTo(app.center)));
      if (live.isNotEmpty) return _LiveEventBanner(live.first);
      return null;
    }
    final s = state;
    if (s is Failed<Nearby>) return _InfoCard('s06/wifi_off', tr('Let’s reconnect'), errorText(s.error), tr('Retry'), () => _load(app.center));
    return null;
  }
}

class _BottomCard extends StatelessWidget {
  const _BottomCard(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => Bx(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        w: double.infinity,
        r: 16,
        bg: Z.white,
        shadow: zShadow(const Color(0x14000000), 10, 6),
        pad: const EdgeInsets.all(12),
        child: child,
      );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard(this.icon, this.title, this.message, this.action, this.onAction);
  final String icon, title, message, action;
  final VoidCallback onAction;
  @override
  Widget build(BuildContext context) => _BottomCard(Rw([
        Bx(w: 40, h: 40, circle: true, bg: Z.lavender, align: Alignment.center, child: Svg(icon, w: 20, h: 20, tint: Z.purple)),
        Expanded(child: Col([T(title, 13, Z.navy, w: bold, maxLines: 1), T(message, 11, Z.secondary, lh: 1.35, maxLines: 3)], gap: 2)),
        Pill(action, onAction),
      ], gap: 12, fill: true));
}

class _LiveEventBanner extends StatelessWidget {
  const _LiveEventBanner(this.e);
  final Event e;
  @override
  Widget build(BuildContext context) {
    final d = eventAt(e).distanceTo(app.center);
    void open() => Nav.go(EventDetailRoute(e.id));
    return _BottomCard(Bx(
      onTap: open,
      child: Rw([
        Bx(w: 40, h: 40, circle: true, bg: Z.coral, align: Alignment.center, child: Svg(eventIcon(e), w: 20, h: 20, tint: Z.white)),
        Expanded(
          child: Col([
            T(e.title, 13, Z.navy, w: bold, maxLines: 1),
            T('${Time.distance(d)} ${tr('away')} · ${tr('Happening right now')}', 11, Z.secondary, maxLines: 1),
          ], gap: 2),
        ),
        Pill(tr(e.hostId == app.me.value?.id ? 'View' : 'Join'), open),
      ], gap: 12, fill: true),
    ));
  }
}

/// UC-03 bước 5: tóm tắt marker vừa chạm.
class _SelectionCard extends StatelessWidget {
  const _SelectionCard(this.sel, this.data, this.onClose);
  final _Selected sel;
  final Nearby? data;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final List<Widget> row;
    switch (sel) {
      case _SelFriend(:final f):
        final cur = data?.friends.where((x) => x.user.id == f.user.id).firstOrNull ?? f;
        final d = LatLon(cur.latitude, cur.longitude).distanceTo(app.center);
        row = [
          Avatar(cur.user, 44, onTap: () => Nav.go(ProfileRoute(cur.user.id))),
          Expanded(
            child: Col([
              T(cur.user.displayName, 14, Z.navy, w: bold, maxLines: 1),
              T('${Time.distance(d)} · ${tr('updated')} ${Time.ago(cur.updatedAt)}', 11, Z.secondary, maxLines: 1),
            ], gap: 2),
          ),
          Pill(tr('Message'), () async {
            try {
              final c = await app.chat.openDirect(cur.user.id);
              Nav.go(ConversationRoute(c.id, cur.user.displayName, otherUserId: cur.user.id));
            } catch (e) {
              toast(errorText(e));
            }
          }),
        ];
      case _SelEvent(:final e):
        row = [
          Bx(w: 44, h: 44, circle: true, bg: e.isLive ? Z.coral : Z.purple, align: Alignment.center, child: Svg(eventIcon(e), w: 20, h: 20, tint: Z.white)),
          Expanded(
            child: Col([
              T(e.title, 14, Z.navy, w: bold, maxLines: 1),
              T(e.isLive ? '${tr('Live now')} · ${e.placeName}' : Time.range(e.startTime, e.endTime), 11, Z.secondary, maxLines: 1),
            ], gap: 2),
          ),
          Pill(tr('View'), () => Nav.go(EventDetailRoute(e.id))),
        ];
      case _SelShop(:final s):
        final deal = s.activeDeal;
        row = [
          const Bx(w: 44, h: 44, circle: true, bg: Z.navy, align: Alignment.center, child: Svg('shop/store', w: 20, h: 20, tint: Z.white)),
          Expanded(
            child: Col([
              T(s.name, 14, Z.navy, w: bold, maxLines: 1),
              T(deal != null ? '⚡ ${deal.title} · ${deal.discount}' : s.address, 11, deal != null ? Z.coral : Z.secondary, maxLines: 1),
            ], gap: 2),
          ),
          Pill(tr('View'), () => Nav.go(ShopDetailRoute(s.id))),
        ];
    }
    return _BottomCard(Rw([
      ...row,
      Semantics(button: true, label: tr('Close'), child: Bx(w: 36, h: 36, align: Alignment.center, onTap: onClose, child: const Svg('s14/x_circle'))),
    ], gap: 12, fill: true));
  }
}

// ---------------------------------------------------------------------------------------------
// Nearby: danh sách bạn bè đang hiện (Figma 04 đang tải · 05 ghost mode · 06 lỗi kết nối)
// ---------------------------------------------------------------------------------------------

class NearbyPage extends StatelessWidget {
  const NearbyPage({super.key});

  @override
  Widget build(BuildContext context) => Load<Nearby>(
        loader: () => app.map.nearby(app.center.latitude, app.center.longitude, types: 'friends'),
        builder: (context, vm) => Watch([app.privacy], builder: (context) {
          if (app.privacy.value.ghostMode) {
            return NearbyScreen(
              NearbyState.ghost,
              onPrimary: () async {
                try {
                  app.setPrivacy(await app.privacyRepo.update({'ghost_mode': false}));
                  vm.reload();
                } catch (e) {
                  toast(errorText(e));
                }
              },
              onPrivacy: () => Nav.go(const PrivacyRoute()),
              onTab: Nav.tab,
              onAdd: showCreateChooser,
            );
          }
          final s = vm.state;
          if (s is Loading<Nearby>) {
            return NearbyScreen(NearbyState.loading,
                onPrimary: () {}, onPrivacy: () => Nav.go(const PrivacyRoute()), onTab: Nav.tab, onAdd: showCreateChooser);
          }
          if (s is Failed<Nearby>) {
            return NearbyScreen(NearbyState.error,
                onPrimary: vm.reload, onPrivacy: () => Nav.go(const PrivacyRoute()), onTab: Nav.tab, onAdd: showCreateChooser);
          }
          final r = s as Ready<Nearby>;
          final friends = [...r.value.friends]
            ..sort((a, b) => LatLon(a.latitude, a.longitude).distanceTo(app.center).compareTo(LatLon(b.latitude, b.longitude).distanceTo(app.center)));
          return TabScaffold(ZTab.map, [
            TopBar('Nearby', onBack: Nav.back, subtitle: tr('Your people, a little closer.'), actions: [
              IconBtn('s04/sliders_horizontal', 'Location privacy', () => Nav.go(const PrivacyRoute()), tint: Z.purple),
            ]),
            OfflineAware(r.offline, vm.reload),
            if (friends.isEmpty)
              Expanded(
                child: SingleChildScrollView(
                  child: EmptyState('A little quiet here', tr('None of your friends are sharing their location right now.'),
                      action: tr('Find friends'), icon: 's03/users', onAction: () => Nav.go(const FriendsRoute(2))),
                ),
              )
            else
              Expanded(
                child: ListView(padding: const EdgeInsets.symmetric(horizontal: 20), children: [
                  gap(10),
                  const T('Around you', 18, Z.navy, w: extraBold),
                  gap(10),
                  for (final f in friends) ...[
                    Bx(
                      w: double.infinity,
                      r: 16,
                      bg: Z.white,
                      border: Z.line,
                      pad: const EdgeInsets.all(14),
                      onTap: () => showOnMap(LatLon(f.latitude, f.longitude)),
                      child: Rw([
                        Avatar(f.user, 44),
                        Expanded(
                          child: Col([
                            T(f.user.displayName, 14, Z.navy, w: bold),
                            T('${tr('Last updated')} ${Time.ago(f.updatedAt)}', 11, Z.secondary),
                          ], gap: 3),
                        ),
                        T(Time.distance(LatLon(f.latitude, f.longitude).distanceTo(app.center)), 12, Z.purple, w: semiBold),
                      ], gap: 12, fill: true),
                    ),
                    gap(10),
                  ],
                ]),
              ),
          ]);
        }),
      );
}

// ---------------------------------------------------------------------------------------------
// Tìm kiếm (UC-04)
// ---------------------------------------------------------------------------------------------

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.query = ''});
  final String query;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late String q = widget.query;
  int type = 0;
  List<SearchHit>? results;
  List<UserProfile> people = [];
  String? error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (q.isNotEmpty) _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _changed() {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      setState(() {
        results = null;
        people = [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    final query = q.trim();
    final t = switch (type) { 1 => 'SHOP', 2 => 'EVENT', _ => null };
    try {
      final r = type == 3 ? <SearchHit>[] : await app.map.search(query, app.center.latitude, app.center.longitude, type: t);
      List<UserProfile> p = [];
      if ((type == 0 || type == 3) && query.length >= 3) {
        try {
          p = await app.users.search(query.toLowerCase());
        } catch (_) {}
      }
      if (!mounted || query != q.trim()) return;
      setState(() {
        results = r;
        people = p;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = results;
    return Screen(
      bg: Z.white,
      child: Col([
        const StatusBarSpace(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Rw([
            const Bx(w: 48, h: 48, align: Alignment.center, onTap: Nav.back, child: Svg('s07/arrow_left')),
            Expanded(
              child: Field(q, (v) {
                q = v;
                _changed();
              }, 'Search places, events, friends...', icon: 's03/search', maxLength: 80),
            ),
          ], fill: true),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Segmented([tr('All'), tr('Shops'), tr('Events'), tr('People')], type, (i) {
            setState(() => type = i);
            _changed();
          }),
        ),
        Expanded(
          child: ImePadding(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              gap(6),
              if (error != null) T(error!, 13, Z.coral),
              for (final u in people)
                Bx(
                  minH: 60,
                  onTap: () => Nav.go(ProfileRoute(u.user.id)),
                  child: Rw([
                    Avatar(u.user, 40),
                    Expanded(child: Col([T(u.user.displayName, 14, Z.navy, w: bold), T('@${u.user.username}', 11, Z.secondary)])),
                    Tag(tr('Person')),
                  ], gap: 12, fill: true),
                ),
              if (list != null)
                for (final h in list) ...[
                  Bx(
                    w: double.infinity,
                    minH: 64,
                    r: 16,
                    bg: Z.white,
                    border: Z.line,
                    pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    onTap: () => showOnMap(LatLon(h.latitude, h.longitude)),
                    child: Rw([
                      Bx(
                        w: 40,
                        h: 40,
                        circle: true,
                        bg: h.type == 'SHOP' ? Z.navy : Z.coral,
                        align: Alignment.center,
                        child: Svg(h.type == 'SHOP' ? 'shop/store' : 's03/calendar_check', w: 18, h: 18, tint: Z.white),
                      ),
                      Expanded(
                        child: Col([
                          T(h.name ?? h.title ?? '', 14, Z.navy, w: bold, maxLines: 1),
                          T([if (h.distanceM != null) Time.distance(h.distanceM), ?(h.address ?? h.placeName)].join(' · '), 11, Z.secondary,
                              maxLines: 1),
                        ], gap: 2),
                      ),
                      Bx(
                        w: 44,
                        h: 44,
                        align: Alignment.center,
                        onTap: () => Nav.go(h.type == 'SHOP' ? ShopDetailRoute(h.id) : EventDetailRoute(h.id)),
                        child: const Svg('conv/arrow_up_right'),
                      ),
                    ], gap: 12, fill: true),
                  ),
                  gap(8),
                ],
              if (q.trim().isNotEmpty && list != null && list.isEmpty && people.isEmpty)
                EmptyState('No results', tr('Try another name or place.'), icon: 's03/search'),
            ]),
          ),
        ),
      ], fill: true, max: true),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Quyền riêng tư vị trí (UC-07 Ghost Mode, UC-23 người xem và thời hạn) — Figma 07
// ---------------------------------------------------------------------------------------------

const _durations = [('1 h', 1.0), ('8 h', 8.0), ('24 h', 24.0), ('Until off', null)];

class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key});
  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  bool hasPermission = true;
  bool busy = false;
  List<FriendItem> friends = [];

  @override
  void initState() {
    super.initState();
    app.hasLocationPermission().then((ok) => mounted ? setState(() => hasPermission = ok) : null);
    app.privacyRepo.get().then(app.setPrivacy, onError: (_) {});
    app.friends.friends().then((f) => mounted ? setState(() => friends = f.value.items) : null, onError: (_) {});
  }

  Future<void> _save(Map<String, dynamic> fields) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      app.setPrivacy(await app.privacyRepo.update(fields));
    } on ApiException catch (e) {
      if (e.code == 'GUARDIAN_CONSENT_REQUIRED') {
        Nav.go(const GuardianConsentRoute());
      } else {
        toast(errorText(e));
      }
    } catch (e) {
      toast(errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Watch([app.privacy], builder: (context) {
        final p = app.privacy.value;
        final ghost = p.ghostMode;
        int current = 3;
        final until = Time.parse(p.shareUntil);
        if (until != null) {
          final left = until.difference(DateTime.now()).inSeconds;
          final i = _durations.indexWhere((d) => d.$2 != null && left <= d.$2! * 3600 + 60);
          if (i >= 0) current = i;
        }
        final hidden = friends.where((f) => p.hiddenFrom.contains(f.user.id)).toList();
        return Screen(
          child: Col([
            const TopBar('Location Privacy', onBack: Nav.back),
            PageBody([
              Bx(
                w: double.infinity,
                r: 16,
                bg: Z.navy,
                pad: const EdgeInsets.all(16),
                child: Rw([
                  const Bx(w: 42, h: 46, r: 14, bg: Z.purple, align: Alignment.center, child: Svg('s07/shield_check')),
                  Expanded(
                    child: Col([
                      const T('Your location. Your rules.', 15, Z.white, w: semiBold),
                      T(tr('Only your latest position is kept, for 15 minutes. No location history.'), 11, const Color(0xFFB9BCD0), lh: 1.5),
                    ], gap: 5),
                  ),
                ], gap: 14, fill: true),
              ),
              if (!hasPermission)
                ZCard([
                  const T('Location permission is off', 14, Z.navy, w: bold),
                  const T("Zenzy needs your location to show you on friends' maps and find events near you.", 12, Z.secondary, lh: 1.4),
                  PrimaryButton(tr('Allow location'), () async {
                    final ok = await askLocation();
                    if (mounted) setState(() => hasPermission = ok);
                  }),
                ]),
              // Ghost mode (2 chạm từ bản đồ: nút thanh trượt → công tắc)
              Bx(
                w: double.infinity,
                r: 16,
                bg: Z.white,
                border: ghost ? Z.purple : Z.line,
                bw: 1.5,
                shadow: zShadow(const Color(0x1233275C), 16, 4),
                pad: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Rw([
                  const Svg('s05/ghost', tint: Z.purple),
                  const Expanded(child: Col([T('Ghost Mode', 15, Z.navy, w: semiBold), T('(Hide location completely)', 11, Z.secondary)], gap: 4)),
                  Toggle(ghost, 'Ghost Mode', (v) => _save({'ghost_mode': v})),
                ], gap: 12, fill: true),
              ),
              Opacity(
                opacity: ghost ? 0.5 : 1,
                child: Col([
                  ZCard([
                    SettingRow(
                      tr('Share my location'),
                      subtitle: p.sharingEnabled
                          ? (p.shareUntil != null ? '${tr('Until')} ${Time.range(p.shareUntil, null)}' : tr('Until you turn it off'))
                          : tr("Off — friends can't see you"),
                      trailing: Toggle(p.sharingEnabled, 'Share my location', (on) {
                        if (on && p.guardianConsentRequired) {
                          Nav.go(const GuardianConsentRoute());
                        } else {
                          _save({'sharing_enabled': on, 'ghost_mode': false});
                        }
                      }, enabled: !ghost),
                    ),
                  ], pad: 4),
                  Col([
                    const T('Who can see my location', 13, Z.navy, w: semiBold),
                    ZCard([
                      for (final (value, icon, label) in const [('FRIENDS', 's07/users1', 'Friends Only'), ('CLOSE_FRIENDS', 's07/lock_keyhole', 'Close Friends')])
                        Bx(
                          w: double.infinity,
                          minH: 48,
                          r: 10,
                          bg: p.audience == value ? const Color(0xFFF5F2FD) : Z.white,
                          pad: const EdgeInsets.symmetric(horizontal: 12),
                          onTap: () {
                            if (!ghost) _save({'audience': value});
                          },
                          child: Rw([
                            Svg(icon),
                            Expanded(child: T(label, 13, Z.navy, w: p.audience == value ? semiBold : medium)),
                            if (p.audience == value) const Svg('s07/check'),
                          ], gap: 10, fill: true),
                        ),
                    ], pad: 4, gap: 0),
                  ], gap: 8, fill: true),
                  Col([
                    const T('Share for', 13, Z.navy, w: semiBold),
                    Segmented([for (final d in _durations) tr(d.$1)], current, (i) {
                      if (ghost) return;
                      final h = _durations[i].$2;
                      _save({'share_until': h == null ? null : Time.inHours(h), 'sharing_enabled': true});
                    }),
                    const T('Sharing stops automatically when the time is up.', 11, Z.secondary),
                  ], gap: 8, fill: true),
                  Col([
                    SectionTitle(tr('Hidden from'), action: tr('Edit list'), onAction: () => _editHidden(p)),
                    const T('These friends won’t see your location.', 11, Z.secondary),
                    ZCard([
                      if (hidden.isEmpty) T(tr('Nobody — all chosen friends can see you.'), 12, Z.secondary),
                      for (final f in hidden)
                        Rw([
                          Avatar(f.user, 32),
                          Expanded(child: Col([T(f.user.displayName, 12, Z.navy, w: semiBold), T('@${f.user.username}', 10, Z.secondary)])),
                          const Svg('s07/eye_off'),
                        ], gap: 10, fill: true),
                    ], pad: 12),
                  ], gap: 10, fill: true),
                  ZCard([
                    SettingRow(tr('Precise location'),
                        subtitle: tr('Share an exact spot when visible. Off: about 1 km.'),
                        trailing: Toggle(p.precise, 'Precise location', (v) => _save({'precise': v}), enabled: !ghost)),
                  ], pad: 4),
                  ZCard([
                    SettingRow(tr('Let others find me by search'),
                        subtitle: tr('Off: people find you only by typing your exact username.'),
                        trailing: Toggle(p.discoverable, 'Let others find me by search', (v) => _save({'discoverable': v}))),
                  ], pad: 4),
                ], gap: 16, fill: true),
              ),
              const Rw([Svg('s07/lock_keyhole1'), T('Ghost Mode overrides all sharing settings.', 10, Z.secondary)],
                  gap: 5, fill: true, main: MainAxisAlignment.center),
            ]),
          ], fill: true, max: true),
        );
      });

  void _editHidden(Privacy p) {
    final chosen = {...p.hiddenFrom};
    showSheet<void>((context, setSheet) => Col([
          T(tr('Hide my location from'), 18, Z.navy, w: extraBold),
          if (friends.isEmpty) T(tr('You have no friends yet.'), 13, Z.secondary),
          for (final f in friends)
            Bx(
              minH: 52,
              onTap: () => setSheet(() => chosen.contains(f.user.id) ? chosen.remove(f.user.id) : chosen.add(f.user.id)),
              child: Rw([
                Avatar(f.user, 36),
                Expanded(child: T(f.user.displayName, 14, Z.navy, w: semiBold)),
                Toggle(chosen.contains(f.user.id), f.user.displayName,
                    (on) => setSheet(() => on ? chosen.add(f.user.id) : chosen.remove(f.user.id))),
              ], gap: 10, fill: true),
            ),
          PrimaryButton(tr('Save'), () {
            closeSheet(context);
            _save({'hidden_from': chosen.toList()});
          }),
        ], gap: 14, fill: true));
  }
}
