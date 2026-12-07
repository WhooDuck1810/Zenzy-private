import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/bottom_nav.dart';
import '../../../ui/design/design.dart';
import '../../../ui/geo_map.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../../../ui/time.dart';
import '../../../ui/topic_icons.dart' show shortDiscount;
import '../data/map_filters.dart';
import '../viewmodel/map_view_model.dart';
import 'map_helpers.dart';
import '../../shops/view/widgets/shop_reviews.dart' show ratingLabel;
import 'widgets/map_filter_sheet.dart';
import 'widgets/map_widgets.dart';
import 'widgets/place_visuals.dart';

/// UC-03: bản đồ thời gian thực của bạn bè, sự kiện và cửa hàng trong 5 km.
/// Chỉ vẽ bản đồ và điều khiển camera; dữ liệu, bộ lọc và quyền vị trí nằm ở [MapViewModel].
class HomeMapPage extends StatefulWidget {
  const HomeMapPage({super.key});
  @override
  State<HomeMapPage> createState() => _HomeMapPageState();
}

class _HomeMapPageState extends State<HomeMapPage> {
  late final vm = MapViewModel(app.map, app, app,
      realtime: app.realtime.events,
      socketConnected: app.realtime.connected,
      filterStorage: const PrefsMapFilterStorage(),
      privacyRepo: app.privacyRepo,
      me: app.me,
      crowdHint: const PrefsCrowdHintStorage());
  final camera = MapCamera();
  bool centeredOnMe = false;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: vm.checkLocation);
    mapFocus.addListener(_focus);
    app.position.addListener(_onPosition);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus());
  }

  @override
  void dispose() {
    _life.dispose();
    mapFocus.removeListener(_focus);
    app.position.removeListener(_onPosition);
    camera.dispose();
    vm.dispose();
    super.dispose();
  }

  /// Tìm kiếm / chi tiết yêu cầu căn bản đồ vào một điểm.
  void _focus() {
    if (!mounted) return;
    final p = takeMapFocus(context);
    if (p == null) return;
    camera.moveTo(p);
    centeredOnMe = true;
  }

  /// Lần đầu biết vị trí thiết bị: đưa camera về đó.
  void _onPosition() {
    final p = app.position.value;
    if (p != null && !centeredOnMe) {
      centeredOnMe = true;
      camera.moveTo(p, 15);
    }
  }

  Future<void> _askLocation() async {
    if (await vm.askLocation()) camera.followMe();
  }

  Future<void> _message(FriendLocation f) async {
    try {
      final c = await app.chat.openDirect(f.user.id);
      Nav.go(ConversationRoute(c.id, f.user.displayName, otherUserId: f.user.id));
    } catch (e) {
      toast(errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          // Cửa hàng và sự kiện chồng lên nhau thì gom nhóm. Bạn bè, sự kiện đang diễn ra và ghim đang chọn luôn hiện riêng.
          final selected = switch (vm.selected) {
            ShopSelection(:final shop) => 's${shop.id}',
            EventSelection(:final event) => 'e${event.id}',
            _ => null,
          };
          final pins = <GeoPin>[
            for (final sh in vm.visibleShops)
              GeoPin(
                  's${sh.id}',
                  LatLon(sh.latitude, sh.longitude),
                  PlaceMarker(PlaceThumb.shop(sh, selected == 's${sh.id}' ? 48 : 38), sh.hasActiveDeal ? Z.coral : Z.navy, sh.name,
                      sh.hasActiveDeal ? shortDiscount(sh.activeDeal?.discount ?? tr('Deal')) : null, () => vm.select(ShopSelection(sh)),
                      selected: selected == 's${sh.id}'),
                  color: Z.navy,
                  clusters: selected != 's${sh.id}'),
            for (final e in vm.visibleEvents)
              GeoPin('e${e.id}', eventAt(e),
                  PlaceMarker(PlaceThumb.event(e, selected == 'e${e.id}' ? 48 : 38), e.isLive ? Z.coralBright : Z.purple, e.title,
                      e.isLive ? 'LIVE · ${e.participantsCount}' : null, () => vm.select(EventSelection(e)),
                      live: e.isLive,
                      selected: selected == 'e${e.id}'),
                  color: Z.purple,
                  clusters: !e.isLive && selected != 'e${e.id}'),
            for (final f in vm.visibleFriends)
              GeoPin('f${f.user.id}', LatLon(f.latitude, f.longitude), FriendMarker(f, () => vm.select(FriendSelection(f))), clusters: false),
          ];
          final navHeight = 64 + MediaQuery.paddingOf(context).bottom;
          return Screen(
            bg: const Color(0xFFE4E9F2),
            child: Stack(children: [
              Positioned.fill(
                child: GeoMap(
                  pins: pins,
                  start: app.center,
                  camera: camera,
                  showMyLocation: vm.hasPermission,
                  attributionBottom: navHeight + 100,
                  onIdle: vm.load,
                  clusterBuilder: (members, zoomIn) => ClusterMarker(members, zoomIn),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Col([
                  const StatusBarSpace(),
                  OfflineAware(vm.offline, vm.retry),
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
                      IconBtn('s03/sliders_horizontal', 'Map filters', () => showMapFilters(vm), badge: vm.privacy.ghostMode || !vm.filters.isDefault),
                    ], gap: 8, fill: true),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    clipBehavior: Clip.none,
                    child: Rw([
                      MapChip('s03/users', _counted('Friends', vm.visibleFriends.length), vm.showFriends, vm.toggleFriends),
                      MapChip('s03/calendar_check', _counted('Events', vm.visibleEvents.length), vm.showEvents, vm.toggleEvents),
                      MapChip('s03/store', _counted('Shops', vm.visibleShops.length), vm.showShops, vm.toggleShops),
                    ], gap: 8),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 16, top: 6),
                    child: Wrap(spacing: 8, runSpacing: 6, children: [
                      const GhostIndicator(),
                      if (vm.filters.personalized)
                        Bx(
                          onTap: () => showMapFilters(vm),
                          child: Tag(
                              vm.hiddenByInterests > 0 ? '${tr('Matching my interests')} · ${vm.hiddenByInterests} ${tr('hidden')}' : tr('Matching my interests'),
                              bg: Z.white,
                              fg: Z.purple),
                        ),
                      if (vm.filters.activeCount > (vm.filters.personalized ? 1 : 0))
                        Bx(onTap: () => showMapFilters(vm), child: Tag('${tr('Filters')} · ${vm.filters.activeCount}', bg: Z.white, fg: Z.coral)),
                      if (vm.loading) Tag(tr('Loading nearby…'), bg: Z.white, fg: Z.secondary),
                    ]),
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
                      child: LocateButton(onTap: vm.hasPermission ? camera.followMe : _askLocation),
                    ),
                  ),
                  ?_bottomCard(),
                  gap(12),
                  const ZenzyBottomNav(ZTab.map, onTab: Nav.tab, onAdd: showCreateChooser),
                ], fill: true),
              ),
            ]),
          );
        },
      );

  /// "Sự kiện · 12"; đang tắt hoặc không có gì thì chỉ có tên.
  static String _counted(String label, int n) => n == 0 ? tr(label) : '${tr(label)} · $n';

  Widget? _bottomCard() {
    final sel = vm.selected;
    if (sel != null) return _SelectionCard(sel, vm, onMessage: _message);
    return switch (vm.hint) {
      MapHint.allowLocation => MapInfoCard(
          's04/locate_fixed',
          tr("See who's around you"),
          tr('Zenzy uses your location only while the app is open, to show friends and events near you.'),
          tr('Allow location'),
          _askLocation,
        ),
      MapHint.locationDenied => MapInfoCard(
          's04/locate_fixed',
          tr('Location is off for Zenzy'),
          tr('The map works without your marker. Turn on location in Settings to show yourself.'),
          tr('Open settings'),
          Geolocator.openAppSettings,
        ),
      MapHint.gpsOff => MapInfoCard('s04/locate_fixed', tr('GPS is off'), tr('Turn on location services so friends can find you.'), tr('Turn on'),
          Geolocator.openLocationSettings),
      MapHint.crowded => _CrowdedCard(vm),
      MapHint.notSharing => MapInfoCard("s03/users", tr("You're not sharing your location"), tr('Choose who can see you and for how long.'),
          tr('Share'), () => Nav.go(const PrivacyRoute())),
      MapHint.noFriends => MapInfoCard('s03/users', tr('No friends on the map yet'),
          tr('Add friends to see them here when they share their location.'), tr('Add friends'), () => Nav.go(const FriendsRoute(2))),
      MapHint.liveEvent => _LiveEventBanner(vm.nearestLiveEvent!, vm),
      MapHint.loadFailed => MapInfoCard(
          's06/wifi_off', tr('Let’s reconnect'), errorText(vm.loadError!), tr('Retry'), vm.retry),
      MapHint.none => null,
    };
  }
}

/// Quanh đây quá nhiều ghim: mời chỉ xem thứ hợp sở thích, hoặc chọn sở thích nếu chưa có. Không tự bật lọc, để người
/// dùng khỏi tưởng cửa hàng bị mất.
class _CrowdedCard extends StatelessWidget {
  const _CrowdedCard(this.vm);
  final MapViewModel vm;

  @override
  Widget build(BuildContext context) {
    final ready = vm.hasInterests;
    return MapBottomCard(Col([
      Rw([
        const Bx(w: 40, h: 40, circle: true, bg: Z.lavender, align: Alignment.center, child: Svg('s04/sparkles', w: 20, h: 20, tint: Z.purple)),
        Expanded(
          child: Col([
            T(tr('{n} places and events around here').replaceFirst('{n}', '${vm.placesCount}'), 14, Z.navy, w: bold),
            T(ready ? 'Only show the ones that match your interests?' : 'Tell us what you like and the map shows only that.', 12, Z.secondary, lh: 1.35),
          ], gap: 2),
        ),
      ], gap: 12, fill: true),
      Rw([
        Expanded(child: Pill(tr('Not now'), vm.snoozeCrowdHint, filled: false)),
        Expanded(child: ready ? Pill(tr('Turn on filter'), vm.acceptCrowdHint) : Pill(tr('Choose interests'), () => Nav.go(const InterestsRoute()))),
      ], gap: 8, fill: true),
    ], gap: 10, fill: true));
  }
}

class _LiveEventBanner extends StatelessWidget {
  const _LiveEventBanner(this.e, this.vm);
  final Event e;
  final MapViewModel vm;
  @override
  Widget build(BuildContext context) {
    void open() => Nav.go(EventDetailRoute(e.id));
    return MapBottomCard(Bx(
      onTap: open,
      child: Rw([
        PlaceThumb.event(e, 40),
        Expanded(
          child: Col([
            T(e.title, 13, Z.navy, w: bold, maxLines: 1),
            T('${Time.distance(vm.distanceTo(e.latitude, e.longitude))} ${tr('away')} · ${tr('Happening right now')}', 12, Z.secondary,
                maxLines: 1),
          ], gap: 2),
        ),
        Pill(tr(e.hostId == app.me.value?.id ? 'View' : 'Join'), open),
      ], gap: 12, fill: true),
    ));
  }
}

/// UC-03 bước 5: tóm tắt marker vừa chạm.
class _SelectionCard extends StatelessWidget {
  const _SelectionCard(this.sel, this.vm, {required this.onMessage});
  final MapSelection sel;
  final MapViewModel vm;
  final ValueChanged<FriendLocation> onMessage;

  @override
  Widget build(BuildContext context) {
    final List<Widget> row;
    switch (sel) {
      case FriendSelection(:final friend):
        final cur = vm.currentOf(friend);
        row = [
          Avatar(cur.user, 44, onTap: () => Nav.go(ProfileRoute(cur.user.id))),
          Expanded(
            child: Col([
              T(cur.user.displayName, 14, Z.navy, w: bold, maxLines: 1),
              T('${Time.distance(vm.distanceTo(cur.latitude, cur.longitude))} · ${tr('updated')} ${Time.ago(cur.updatedAt)}', 12, Z.secondary,
                  maxLines: 1),
            ], gap: 2),
          ),
          Pill(tr('Message'), () => onMessage(cur)),
        ];
      case EventSelection(event: final e):
        row = [
          PlaceThumb.event(e, 44),
          Expanded(
            child: Col([
              T(e.title, 14, Z.navy, w: bold, maxLines: 1),
              T(e.isLive ? '${tr('Live now')} · ${e.placeName}' : Time.range(e.startTime, e.endTime), 12, Z.secondary, maxLines: 1),
            ], gap: 2),
          ),
          Pill(tr('View'), () => Nav.go(EventDetailRoute(e.id))),
        ];
      case ShopSelection(shop: final s):
        final deal = s.activeDeal;
        row = [
          PlaceThumb.shop(s, 44),
          Expanded(
            child: Col([
              T(s.name, 14, Z.navy, w: bold, maxLines: 1),
              T(deal != null ? '⚡ ${deal.title} · ${deal.discount}' : [?ratingLabel(s), s.address].join(' · '), 12, deal != null ? Z.coral : Z.secondary,
                  maxLines: 1),
            ], gap: 2),
          ),
          Pill(tr('View'), () => Nav.go(ShopDetailRoute(s.id))),
        ];
    }
    return MapBottomCard(Rw([
      ...row,
      Semantics(
          button: true, label: tr('Close'), child: Bx(w: 36, h: 36, align: Alignment.center, onTap: vm.clearSelection, child: const Svg('s14/x_circle'))),
    ], gap: 12, fill: true));
  }
}
