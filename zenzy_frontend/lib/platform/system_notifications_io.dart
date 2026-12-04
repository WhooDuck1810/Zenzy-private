import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notify_permission.dart';

/// Thông báo hệ thống trên Android (và iOS khi có thư mục ios/), qua flutter_local_notifications.
class SystemNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _askedKey = 'notify_permission_asked';

  bool get _mobile => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  Future<void> init(void Function(Map<String, String> data) onOpen) async {
    if (!_mobile) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_zenzy'),
          // Không tự hỏi quyền lúc mở app: hỏi đúng lúc (spec 3.2), qua [request].
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
        onDidReceiveNotificationResponse: (r) => onOpen(_decode(r.payload)),
      );
      await _android?.createNotificationChannel(const AndroidNotificationChannel(
        pushChannelId,
        'Zenzy alerts',
        description: 'Friend requests, join requests, messages and moderation results',
        importance: Importance.high,
      ));
      _ready = true;
    } catch (e) {
      debugPrint('notifications init failed: $e');
    }
  }

  /// Dữ liệu của thông báo đã mở app (app đang tắt hẳn và người dùng bấm vào thông báo).
  Future<Map<String, String>?> launchData() async {
    if (!_ready) return null;
    try {
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d == null || !d.didNotificationLaunchApp) return null;
      return _decode(d.notificationResponse?.payload);
    } catch (_) {
      return null;
    }
  }

  Future<NotifyPermission> permission() async {
    if (!_ready) return NotifyPermission.unsupported;
    try {
      final enabled = _android != null
          ? await _android!.areNotificationsEnabled()
          : (await _ios?.checkPermissions())?.isEnabled;
      if (enabled == true) return NotifyPermission.granted;
      final asked = (await SharedPreferences.getInstance()).getBool(_askedKey) ?? false;
      return asked ? NotifyPermission.denied : NotifyPermission.notAsked;
    } catch (_) {
      return NotifyPermission.unsupported;
    }
  }

  /// Hiện hộp thoại xin quyền của hệ điều hành (Android 13+ hỏi lúc chạy; bản cũ hơn đã có sẵn quyền).
  Future<bool> request() async {
    if (!_ready) return false;
    try {
      (await SharedPreferences.getInstance()).setBool(_askedKey, true);
      final ok = _android != null
          ? await _android!.requestNotificationsPermission()
          : await _ios?.requestPermissions(alert: true, badge: true, sound: true);
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> show(int id, String title, String body, Map<String, String> data) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: jsonEncode(data),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            pushChannelId,
            'Zenzy alerts',
            importance: Importance.high,
            priority: Priority.high,
            color: const Color(0xFFFF5C5C),
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      debugPrint('show notification failed: $e');
    }
  }

  /// Mở trang Cài đặt của app để người dùng tự bật lại quyền đã từ chối.
  Future<void> openSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
  }

  static Map<String, String> _decode(String? payload) {
    if (payload == null || payload.isEmpty) return const {};
    try {
      return {for (final e in (jsonDecode(payload) as Map).entries) '${e.key}': '${e.value}'};
    } catch (_) {
      return const {};
    }
  }
}
