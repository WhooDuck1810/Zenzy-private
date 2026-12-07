import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart';
import '../../../data/models.dart';
import '../../../data/realtime.dart';
import '../../../models/lat_lon.dart';
import '../../../services/location_service.dart';
import '../../interests/interests.dart';
import '../../privacy/data/privacy_repository.dart';
import '../../privacy/data/privacy_store.dart';
import '../data/map_filters.dart';
import '../data/map_repository.dart';

/// Marker đang được chọn trên bản đồ (UC-03 bước 5).
sealed class MapSelection {
  const MapSelection();
}

class FriendSelection extends MapSelection {
  const FriendSelection(this.friend);
  final FriendLocation friend;
}

class EventSelection extends MapSelection {
  const EventSelection(this.event);
  final Event event;
}

class ShopSelection extends MapSelection {
  const ShopSelection(this.shop);
  final Shop shop;
}

/// Thẻ gợi ý ở đáy bản đồ khi không có marker nào được chọn, theo thứ tự ưu tiên.
enum MapHint {
  /// Chưa xin quyền vị trí.
  allowLocation,

  /// Người dùng đã từ chối quyền vị trí: phải mở Cài đặt.
  locationDenied,
  gpsOff,

  /// Quá nhiều cửa hàng và sự kiện: gợi ý chỉ xem thứ hợp sở thích, xem [MapViewModel.placesCount].
  crowded,
  notSharing,
  noFriends,

  /// Có live pin gần đây, xem [MapViewModel.nearestLiveEvent].
  liveEvent,

  /// Không tải được dữ liệu, xem [MapViewModel.state].
  loadFailed,
  none,
}

/// UC-03: bản đồ thời gian thực của bạn bè, sự kiện và cửa hàng trong 5 km (SEQ-01).
class MapViewModel extends ChangeNotifier {
  MapViewModel(
    this._repo,
    this._location,
    this._privacy, {
    required Stream<RtEvent> realtime,
    required ValueListenable<bool> socketConnected,
    this.loadDelay = const Duration(milliseconds: 250),
    this.fallbackEvery = const Duration(seconds: 30),
    MapFilterStorage? filterStorage,
    PrivacyRepository? privacyRepo,
    ValueListenable<Me?>? me,
    CrowdHintStorage? crowdHint,
  })  : _socketConnected = socketConnected,
        _filterStorage = filterStorage,
        _privacyRepo = privacyRepo,
        _me = me,
        _crowdHint = crowdHint {
    center = _location.center;
    load(center);
    _restoreFilters();
    _loadCrowdHint();
    _me?.addListener(_notify);
    _sub = realtime.listen(_onRealtime);
    // REST dự phòng khi socket mất (spec 4.2), cùng nhịp với cập nhật vị trí.
    _fallback = Timer.periodic(fallbackEvery, (_) {
      if (!_socketConnected.value) load(center, silent: true);
    });
    _privacy.privacy.addListener(_notify);
    checkLocation();
  }

  final MapRepository _repo;
  final LocationService _location;
  final PrivacyStore _privacy;
  final ValueListenable<bool> _socketConnected;
  final MapFilterStorage? _filterStorage;
  final PrivacyRepository? _privacyRepo;
  final ValueListenable<Me?>? _me;
  final CrowdHintStorage? _crowdHint;

  /// Chờ bản đồ đứng yên chừng này rồi mới tải, để không gọi API liên tục khi đang kéo.
  final Duration loadDelay;
  final Duration fallbackEvery;

  Ui<Nearby> state = const Loading();

  /// Tâm của lần tải gần nhất.
  late LatLon center;

  /// Bộ lọc đang dùng; lưu lại giữa các lần mở app.
  MapFilters filters = const MapFilters();
  MapSelection? selected;

  /// Đang lưu Ghost Mode từ sheet bộ lọc.
  bool savingGhost = false;

  bool hasPermission = false;

  /// Người dùng vừa từ chối quyền vị trí.
  bool permissionDenied = false;
  bool gpsOn = true;

  Timer? _debounce;
  Timer? _fallback;
  StreamSubscription<RtEvent>? _sub;
  int _generation = 0;
  bool _disposed = false;

  Nearby? get data => switch (state) { Ready<Nearby>(:final value) => value, _ => null };
  bool get offline => switch (state) { Ready<Nearby>(:final offline) => offline, _ => false };
  bool get loading => state is Loading<Nearby>;

  /// Lỗi của lần tải đầu, null khi đang tải hoặc đã có dữ liệu.
  Object? get loadError => switch (state) { Failed<Nearby>(:final error) => error, _ => null };
  Privacy get privacy => _privacy.privacy.value;

  // ---- marker ---------------------------------------------------------------------------------

  bool get showFriends => filters.friends;
  bool get showEvents => filters.events;
  bool get showShops => filters.shops;

  List<FriendLocation> get visibleFriends => showFriends ? (data?.friends ?? const []) : const [];
  List<Event> get visibleEvents => !showEvents
      ? const []
      : [
          for (final e in data?.events ?? const <Event>[])
            if (filters.eventTypes.isEmpty || filters.eventTypes.contains(e.type)) e,
        ];
  List<Shop> get visibleShops => !showShops
      ? const []
      : [
          for (final s in data?.shops ?? const <Shop>[])
            if (!filters.dealsOnly || s.hasActiveDeal) s,
        ];

  /// Số sự kiện và cửa hàng server bỏ ra vì không hợp sở thích (chỉ khi lọc theo sở thích).
  int get hiddenByInterests => (data?.personalized ?? false) ? data!.hiddenCount : 0;

  // ---- gợi ý khi bản đồ quá đông ---------------------------------------------------------------

  /// Từ chừng này cửa hàng và sự kiện trở lên thì gợi ý lọc theo sở thích.
  static const crowdedFrom = 20;

  /// Bấm "Để sau" hoặc "Bật lọc" thì chừng này mới gợi ý lại.
  static const crowdHintPause = Duration(days: 7);

  /// Không hiện gợi ý cho tới khi đọc xong lần tạm ẩn trước.
  bool _crowdHintReady = false;

  int get placesCount => visibleEvents.length + visibleShops.length;
  bool get hasInterests => _me?.value?.interests.isNotEmpty ?? false;

  bool get _crowded {
    final me = _me?.value;
    if (!_crowdHintReady || me == null || offline || filters.personalized || placesCount < crowdedFrom) return false;
    if (me.interests.isEmpty) return true;
    // Lọc xong mà không còn gì, hoặc không bớt được gì, thì đừng gợi ý.
    final matching = visibleEvents.where((e) => matchesInterests(me.interests, e.tags, eventType: e.type)).length +
        visibleShops.where((s) => matchesInterests(me.interests, s.tags)).length;
    return matching > 0 && matching < placesCount;
  }

  Future<void> _loadCrowdHint() async {
    final storage = _crowdHint;
    if (storage == null) return;
    final until = await storage.snoozedUntil();
    _crowdHintReady = until == null || DateTime.now().isAfter(until);
    _notify();
  }

  /// "Để sau".
  void snoozeCrowdHint() {
    _crowdHintReady = false;
    unawaited(_crowdHint?.snooze(DateTime.now().add(crowdHintPause)));
    _notify();
  }

  /// "Bật lọc": chỉ còn thứ hợp sở thích. Cũng tạm ẩn gợi ý, để tắt lọc đi thì không bị hỏi lại ngay.
  void acceptCrowdHint() {
    snoozeCrowdHint();
    setFilters(filters.copyWith(personalized: true));
  }

  void toggleFriends() => setFilters(filters.copyWith(friends: !filters.friends));
  void toggleEvents() => setFilters(filters.copyWith(events: !filters.events));
  void toggleShops() => setFilters(filters.copyWith(shops: !filters.shops));

  void toggleEventType(String type) {
    final next = {...filters.eventTypes};
    if (!next.remove(type)) next.add(type);
    // Chọn đủ mọi loại cũng là "mọi loại".
    setFilters(filters.copyWith(eventTypes: next.length == mapEventTypes.length ? const {} : next));
  }

  void toggleDealsOnly() => setFilters(filters.copyWith(dealsOnly: !filters.dealsOnly));
  void setRadiusKm(int km) => setFilters(filters.copyWith(radiusKm: km));
  void togglePersonalized() => setFilters(filters.copyWith(personalized: !filters.personalized));
  void resetFilters() => setFilters(const MapFilters());

  /// Đổi bộ lọc: lọc lại ngay trên máy; bán kính hoặc sở thích đổi thì tải lại từ server.
  void setFilters(MapFilters next) {
    final reload = !next.sameQuery(filters);
    filters = next;
    final sel = selected;
    if ((sel is ShopSelection && !visibleShops.any((s) => s.id == sel.shop.id)) ||
        (sel is EventSelection && !visibleEvents.any((e) => e.id == sel.event.id)) ||
        (sel is FriendSelection && !showFriends)) {
      selected = null;
    }
    _notify();
    unawaited(_filterStorage?.save(next));
    if (reload) load(center, silent: true);
  }

  Future<void> _restoreFilters() async {
    final saved = await _filterStorage?.load();
    if (saved == null || _disposed || !filters.isDefault) return;
    setFilters(saved);
  }

  /// Bật/tắt Ghost Mode ngay từ sheet bộ lọc (2 chạm từ bản đồ). True nếu đã lưu.
  Future<bool> setGhostMode(bool on) async {
    final repo = _privacyRepo;
    if (repo == null || savingGhost) return false;
    savingGhost = true;
    _notify();
    try {
      _privacy.setPrivacy(await repo.update({'ghost_mode': on}));
      return true;
    } catch (_) {
      return false;
    } finally {
      savingGhost = false;
      _notify();
    }
  }

  void select(MapSelection s) => _change(() => selected = s);
  void clearSelection() => _change(() => selected = null);

  /// Vị trí mới nhất của một người bạn đã chọn (marker vẫn di chuyển sau khi chọn).
  FriendLocation currentOf(FriendLocation f) {
    for (final x in data?.friends ?? const <FriendLocation>[]) {
      if (x.user.id == f.user.id) return x;
    }
    return f;
  }

  /// Khoảng cách (mét) từ thiết bị tới một điểm.
  double distanceTo(double latitude, double longitude) => LatLon(latitude, longitude).distanceTo(_location.center);

  /// Live pin gần người dùng nhất, null nếu không có.
  Event? get nearestLiveEvent {
    final live = [
      for (final e in data?.events ?? const <Event>[])
        if (e.isLive) e,
    ]..sort((a, b) => distanceTo(a.latitude, a.longitude).compareTo(distanceTo(b.latitude, b.longitude)));
    return live.isEmpty ? null : live.first;
  }

  /// Thẻ gợi ý cần hiện khi không có marker nào được chọn.
  MapHint get hint {
    // Chưa trả lời về vị trí thì hỏi vị trí trước; đã từ chối thì gợi ý lọc vẫn được hiện.
    if (!hasPermission && !permissionDenied) return MapHint.allowLocation;
    if (_crowded) return MapHint.crowded;
    if (!hasPermission) return MapHint.locationDenied;
    if (!gpsOn) return MapHint.gpsOff;
    final p = privacy;
    if (!p.sharingEnabled && !p.ghostMode) return MapHint.notSharing;
    final d = data;
    if (d != null) {
      final hasLive = d.events.any((e) => e.isLive);
      if (d.friends.isEmpty && showFriends && !hasLive) return MapHint.noFriends;
      return hasLive ? MapHint.liveEvent : MapHint.none;
    }
    return state is Failed<Nearby> ? MapHint.loadFailed : MapHint.none;
  }

  // ---- tải dữ liệu ----------------------------------------------------------------------------

  /// Tải mọi thứ quanh [at]. [silent]: không hiện trạng thái đang tải và không chờ.
  void load(LatLon at, {bool silent = false}) {
    center = at;
    _debounce?.cancel();
    if (!silent && state is! Ready<Nearby>) _setState(const Loading());
    _debounce = Timer(silent ? Duration.zero : loadDelay, () async {
      final gen = ++_generation;
      try {
        final f = await _repo.nearby(at.latitude, at.longitude, radius: filters.radiusKm * 1000, personalized: filters.personalized);
        if (_disposed || gen != _generation) return;
        offlineStatus.value = f.offline;
        _setState(Ready(f.value, offline: f.offline));
      } catch (e) {
        if (_disposed || gen != _generation) return;
        if (e is OfflineException) offlineStatus.value = true;
        // Đang có dữ liệu thì giữ nguyên; chỉ báo lỗi khi chưa có gì để hiện.
        if (state is! Ready<Nearby>) _setState(Failed(e));
      }
    });
  }

  /// Tải lại quanh vị trí thiết bị (nút "Thử lại").
  void retry() => load(_location.center);

  void _onRealtime(RtEvent e) {
    final cur = data;
    if (cur == null) return;
    switch (e) {
      case LocationUpdate():
        if (cur.friends.any((f) => f.user.id == e.userId)) {
          _setData(cur.copyWith(friends: [
            for (final f in cur.friends) f.user.id == e.userId ? f.moved(e.latitude, e.longitude, e.updatedAt) : f,
          ]));
        } else {
          load(center, silent: true); // bạn mới xuất hiện: tải lại để có hồ sơ
        }
      case LocationHide():
        // Bạn bật Ghost Mode: gỡ marker ngay (NFR-04).
        _setData(cur.copyWith(friends: [
          for (final f in cur.friends)
            if (f.user.id != e.userId) f,
        ]));
      case EventChanged():
        load(center, silent: true);
      default:
    }
  }

  void _setData(Nearby n) => _setState(Ready(n, offline: offline));

  // ---- quyền vị trí ---------------------------------------------------------------------------

  /// Đọc lại quyền vị trí và trạng thái GPS (khi mở màn hình và khi app quay lại).
  Future<void> checkLocation() async {
    final ok = await _location.hasLocationPermission();
    final gps = await _location.gpsEnabled();
    if (ok) await _location.startLocation();
    if (_disposed) return;
    hasPermission = ok;
    gpsOn = gps;
    _notify();
  }

  /// Xin quyền vị trí; true nếu được cấp.
  Future<bool> askLocation() async {
    final ok = await _location.requestLocationPermission();
    if (_disposed) return ok;
    hasPermission = ok;
    permissionDenied = !ok;
    _notify();
    return ok;
  }

  // ---------------------------------------------------------------------------------------------

  void _setState(Ui<Nearby> s) {
    state = s;
    _notify();
  }

  void _change(VoidCallback f) {
    f();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _fallback?.cancel();
    _sub?.cancel();
    _privacy.privacy.removeListener(_notify);
    _me?.removeListener(_notify);
    super.dispose();
  }
}
