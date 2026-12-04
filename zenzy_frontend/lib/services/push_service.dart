import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../core/config/env.dart';
import '../platform/system_notifications.dart';

/// Lớp Service của thông báo (spec 4.5: PushService, PermissionService cho thông báo).
///
/// - Thông báo hệ thống do chính app hiện khi app còn chạy nhưng ở nền ([show]).
/// - Quyền hiện thông báo ([permission], [request]).
/// - FCM: thông báo đẩy khi app đã tắt hẳn. Chỉ bật khi build có `FCM_*` ([Env.fcmConfigured]) và
///   không phải web. Khi FCM chạy, server gửi đẩy cho lúc app không còn kết nối socket.
class PushService {
  PushService([SystemNotifications? system]) : system = system ?? SystemNotifications();

  final SystemNotifications system;

  /// Gọi khi người dùng bấm vào một thông báo (của app hoặc của FCM).
  void Function(Map<String, String> data)? onOpen;

  /// Token FCM hiện tại; null khi không dùng FCM.
  String? get fcmToken => _fcmToken;
  String? _fcmToken;
  bool get fcmActive => _fcmToken != null;

  bool _fcmReady = false;
  StreamSubscription<String>? _refreshSub;

  bool get _fcmAvailable => !kIsWeb && Env.fcmConfigured && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    await system.init((d) => onOpen?.call(d));
    if (!_fcmAvailable) return;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: Env.fcmApiKey,
          appId: Env.fcmAppId,
          messagingSenderId: Env.fcmSenderId,
          projectId: Env.fcmProjectId,
        ),
      );
      _fcmReady = true;
      // Bấm vào thông báo FCM khi app ở nền, hoặc khi app đã tắt hẳn.
      FirebaseMessaging.onMessageOpenedApp.listen((m) => onOpen?.call(_data(m)));
    } catch (e) {
      debugPrint('Firebase init failed: $e');
    }
  }

  /// Dữ liệu của thông báo đã mở app từ trạng thái tắt hẳn (của app hoặc của FCM).
  Future<Map<String, String>?> launchData() async {
    final local = await system.launchData();
    if (local != null) return local;
    if (!_fcmReady) return null;
    try {
      final m = await FirebaseMessaging.instance.getInitialMessage();
      return m == null ? null : _data(m);
    } catch (_) {
      return null;
    }
  }

  Future<NotifyPermission> permission() => system.permission();
  Future<bool> request() => system.request();
  Future<void> openSettings() => system.openSettings();

  Future<void> show(int id, String title, String body, Map<String, String> data) => system.show(id, title, body, data);

  /// Lấy token FCM (cần quyền thông báo) và báo cho server qua [register]; token đổi thì báo lại.
  Future<void> startFcm(Future<void> Function(String token) register) async {
    if (!_fcmReady || _fcmToken != null) return;
    try {
      // Server gửi theo registration token (`message.token` của FCM HTTP v1), nên vẫn dùng getToken.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await register(token);
      _fcmToken = token;
      // ignore: deprecated_member_use
      _refreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((t) async {
        try {
          await register(t);
          _fcmToken = t;
        } catch (_) {}
      });
    } catch (e) {
      debugPrint('FCM token failed: $e');
    }
  }

  /// Khi đăng xuất: gỡ token khỏi server ([unregister]) để máy này không nhận đẩy của tài khoản cũ.
  Future<void> stopFcm(Future<void> Function(String token) unregister) async {
    final token = _fcmToken;
    _fcmToken = null;
    await _refreshSub?.cancel();
    _refreshSub = null;
    if (token == null) return;
    try {
      await unregister(token);
    } catch (_) {}
  }

  static Map<String, String> _data(RemoteMessage m) => {for (final e in m.data.entries) e.key: '${e.value}'};
}
