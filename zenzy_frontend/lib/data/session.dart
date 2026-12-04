import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../core/config/env.dart';
import '../core/state/load_state.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/auth_session.dart';
import '../features/chat/data/chat_repository.dart';
import '../features/chat/data/chat_session.dart';
import '../features/events/data/event_repository.dart';
import '../features/feed/data/post_repository.dart';
import '../features/friends/data/friend_repository.dart';
import '../features/map/data/location_repository.dart';
import '../features/map/data/map_repository.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/privacy/data/privacy_repository.dart';
import '../features/privacy/data/privacy_store.dart';
import '../features/profile/data/account_session.dart';
import '../features/profile/data/user_repository.dart';
import '../features/report/data/report_repository.dart';
import '../features/shops/data/shop_repository.dart';
import '../models/lat_lon.dart';
import '../services/location_service.dart';
import '../platform/notify_permission.dart';
import '../services/push_service.dart';
import 'google_auth.dart';
import 'api.dart';
import 'models.dart';
import 'realtime.dart';
import 'token_store.dart';

export '../models/lat_lon.dart';

/// Thảo Điền, TP.HCM: nơi bản đồ mở ra khi chưa biết vị trí thiết bị.
const defaultCenter = LatLon(Env.homeLat, Env.homeLng);

/// Toàn bộ app dùng chung: API client, repository, socket, chia sẻ vị trí và tài khoản đang đăng nhập.
/// Tạo một lần khi khởi động ([Zenzy.init]).
class Zenzy implements AccountSession, AuthSession, ChatSession, LocationService, PrivacyStore {
  Zenzy._();
  static late final Zenzy instance;

  final tokens = TokenStore();
  late final api = Api(Env.apiBaseUrl, tokens);
  late final realtime = Realtime(Env.apiBaseUrl, () => tokens.access, (stale) => api.refreshIfStale(stale));

  late final auth = AuthRepository(api);
  late final users = UserRepository(api);
  late final privacyRepo = PrivacyRepository(api);
  late final map = MapRepository(api);
  late final location = LocationRepository(api);
  late final friends = FriendRepository(api);
  late final events = EventRepository(api);
  late final shops = ShopRepository(api);
  late final posts = PostRepository(api);
  late final chat = ChatRepository(api);
  late final notifications = NotificationRepository(api);
  late final reports = ReportRepository(api);

  /// Thông báo hệ thống, quyền thông báo và FCM (spec 4.5, PushService).
  final push = PushService();

  @override
  final ValueNotifier<Me?> me = ValueNotifier(null);
  @override
  final ValueNotifier<Privacy> privacy = ValueNotifier(const Privacy());
  final unreadNotifications = ValueNotifier(0);

  /// True khi lần gọi API gần nhất thất bại vì mất mạng (điều khiển các banner offline).
  final offline = offlineStatus;

  /// Vị trí thiết bị gần nhất, null khi chưa có quyền vị trí.
  @override
  final ValueNotifier<LatLon?> position = ValueNotifier(null);
  @override
  LatLon get center => position.value ?? defaultCenter;

  /// Tăng mỗi khi phiên kết thúc, để giao diện quay về màn đăng nhập.
  final loggedOutTick = ValueNotifier(0);

  /// Hội thoại đang mở; tin nhắn của nó không bật thông báo.
  @override
  String? activeConversation;

  /// Đang xem danh sách thông báo (danh sách tự cập nhật nên không cần banner).
  bool Function() viewingNotifications = _no;
  static bool _no() => false;

  /// App đang hiện trên màn hình (false khi ở nền hoặc tab trình duyệt bị ẩn).
  bool foreground = true;

  /// Id người dùng đang đăng nhập (có ngay từ bộ nhớ, trước khi tải xong hồ sơ).
  String? get myId => me.value?.id ?? tokens.userId;

  /// Mở màn hình mà một thông báo trỏ tới; giao diện gán khi khởi động (xem `ZenzyApp`).
  void Function(Map<String, String> data)? openTarget;

  bool get loggedIn => tokens.loggedIn;

  final _sessionSubs = <StreamSubscription<dynamic>>[];
  final _timers = <Timer>[];
  VoidCallback? _connectedListener;

  static Future<void> init() async {
    final z = Zenzy._();
    instance = z;
    await z.tokens.load();
    await z.chat.loadQueue();
    z.api.onSessionExpired = z.endSession;
    z.push.onOpen = z.openNotification;
    await z.push.init();
    if (z.loggedIn) z.startSession();
  }

  // ---- phiên đăng nhập ----------------------------------------------------------------------

  @override
  Future<void> onAuthenticated(AuthResponse r) async {
    await tokens.save(r.tokens.accessToken, r.tokens.refreshToken, r.user.id);
    me.value = r.user;
    startSession();
  }

  /// Bật socket, chia sẻ vị trí, hàng đợi offline và bộ đếm cho người dùng đã đăng nhập.
  void startSession() {
    if (_timers.isNotEmpty) return;
    realtime.connect();
    refreshMe();
    _sessionSubs.add(realtime.events.listen((e) {
      if (e is NewNotification) unreadNotifications.value++;
    }));
    // Hàng đợi chat offline: thử lại mỗi 10 giây và mỗi khi socket kết nối lại.
    _timers.add(Timer.periodic(const Duration(seconds: 10), (_) {
      if (chat.queued.value.isNotEmpty) chat.flush();
    }));
    _connectedListener = () {
      if (realtime.connected.value) chat.flush();
    };
    realtime.connected.addListener(_connectedListener!);
    _countUnread();
    _timers.add(Timer.periodic(const Duration(seconds: 60), (_) => _countUnread()));
    startLocation();
    _prepareAlerts();
  }

  Future<void> _countUnread() async {
    try {
      unreadNotifications.value = (await notifications.list()).value.unreadCount;
    } catch (_) {}
  }

  /// Tải những gì cảnh báo cần biết (loại thông báo đang bật, chat tắt tiếng) và bật FCM nếu đã có quyền.
  Future<void> _prepareAlerts() async {
    try {
      await notifications.settings();
    } catch (_) {}
    try {
      await chat.conversations();
    } catch (_) {}
    if (await push.permission() == NotifyPermission.granted) await startPush();
  }

  /// Đã có quyền thông báo: đăng ký FCM của máy này với server (khi build có cấu hình FCM).
  Future<void> startPush() async {
    if (loggedIn) await push.startFcm(notifications.registerDevice);
  }

  // ---- vòng đời app và thông báo (UC-22) -----------------------------------------------------

  /// App xuống nền. Khi có FCM, ngắt socket để server biết máy đã rời app và gửi đẩy qua FCM (không
  /// bị lỡ khi hệ điều hành đóng băng app). Không có FCM thì giữ socket để app tự hiện thông báo.
  void appPaused() {
    foreground = false;
    if (push.fcmActive && !_socketPaused) {
      _socketPaused = true;
      realtime.disconnect();
    }
  }

  bool _socketPaused = false;

  /// App trở lại màn hình: nối lại socket nếu đã ngắt và cập nhật số thông báo chưa đọc.
  void appResumed() {
    if (foreground) return;
    foreground = true;
    if (!loggedIn) return;
    if (_socketPaused) {
      _socketPaused = false;
      realtime.connect();
    }
    _countUnread();
  }

  /// Người dùng bấm vào một thông báo (banner, thông báo hệ thống hoặc FCM): đánh dấu đã đọc và mở
  /// đúng màn hình.
  void openNotification(Map<String, String> data) {
    if (!loggedIn) return;
    final id = data['notification_id'];
    if (id != null) {
      notifications.read(id).then((_) => _countUnread()).catchError((_) {});
    }
    openTarget?.call(data);
  }

  @override
  void setMe(Me profile) => me.value = profile;

  @override
  Future<void> refreshMe() async {
    try {
      final r = await auth.me();
      me.value = r.value.profile;
      privacy.value = r.value.privacy;
      offline.value = r.offline;
    } catch (_) {}
  }

  @override
  void setPrivacy(Privacy p) {
    privacy.value = p;
    startLocation();
  }

  @override
  Future<void> logout() async {
    // Gỡ token đẩy khi còn đăng nhập, để máy này không nhận thông báo của tài khoản cũ.
    await push.stopFcm(notifications.unregisterDevice);
    await GoogleAuth.instance.signOut();
    final refresh = tokens.refresh;
    if (refresh != null) await auth.logout(refresh);
    await endSession();
  }

  @override
  Future<void> endSession() async {
    for (final s in _sessionSubs) {
      s.cancel();
    }
    _sessionSubs.clear();
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    if (_connectedListener != null) realtime.connected.removeListener(_connectedListener!);
    _connectedListener = null;
    realtime.disconnect();
    _socketPaused = false;
    stopLocation();
    await push.stopFcm((_) async {});
    chat.mutedIds.clear();
    notifications.knownSettings = const {};
    await api.clearCache();
    await tokens.clear();
    me.value = null;
    privacy.value = const Privacy();
    unreadNotifications.value = 0;
    loggedOutTick.value++;
  }

  void markNotificationsRead() => unreadNotifications.value = 0;

  // ---- chia sẻ vị trí (spec 3.2 / 4.2) ----------------------------------------------------

  StreamSubscription<Position>? _positionSub;
  LatLon? _lastSent;
  DateTime _lastSentAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Future<bool> hasLocationPermission() async {
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  }

  /// Xin quyền vị trí; true nếu được cấp (khi đó bắt đầu đọc vị trí).
  @override
  Future<bool> requestLocationPermission() async {
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    final ok = p == LocationPermission.always || p == LocationPermission.whileInUse;
    if (ok) await startLocation();
    return ok;
  }

  @override
  Future<bool> gpsEnabled() => Geolocator.isLocationServiceEnabled();

  /// Bắt đầu đọc vị trí nếu đã có quyền và đang đăng nhập.
  @override
  Future<void> startLocation() async {
    if (!loggedIn || !await hasLocationPermission()) {
      stopLocation();
      return;
    }
    if (_positionSub != null) return;
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) _onPosition(last);
    } catch (_) {}
    // Mỗi 15 giây: nhịp "đang di chuyển"; khi đứng yên thì _onPosition gửi thưa hơn.
    _positionSub = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(accuracy: LocationAccuracy.high, intervalDuration: const Duration(seconds: 15)),
    ).listen(_onPosition, onError: (_) {});
  }

  void stopLocation() {
    _positionSub?.cancel();
    _positionSub = null;
  }

  void _onPosition(Position pos) {
    final p = LatLon(pos.latitude, pos.longitude);
    position.value = p;
    final pr = privacy.value;
    // Chỉ gửi khi đang bật chia sẻ; Ghost Mode thì không gửi gì cả (US-07).
    if (pr.ghostMode || !pr.sharingEnabled) return;
    final now = DateTime.now();
    final moved = _lastSent == null || _lastSent!.distanceTo(p) > 20;
    if (moved || now.difference(_lastSentAt) >= const Duration(minutes: 2)) {
      _lastSent = p;
      _lastSentAt = now;
      location.send(p.latitude, p.longitude, pos.accuracy).catchError((Object e) async {
        if (e is ApiException && e.code == 'SHARING_OFF') {
          try {
            privacy.value = await privacyRepo.get();
          } catch (_) {}
        }
      });
    }
  }
}

/// Lối tắt tới phiên dùng chung của app.
Zenzy get app => Zenzy.instance;
