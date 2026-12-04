import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'notify_permission.dart';

/// Bản web: Notification API của trình duyệt. Chỉ hiện được khi tab Zenzy còn mở (đang ở tab khác hoặc
/// thu nhỏ); khi đóng tab thì không còn gì chạy để nhận thông báo.
class SystemNotifications {
  void Function(Map<String, String> data)? _onOpen;

  bool get _supported => web.window.has('Notification');

  Future<void> init(void Function(Map<String, String> data) onOpen) async => _onOpen = onOpen;

  Future<Map<String, String>?> launchData() async => null;

  Future<NotifyPermission> permission() async {
    if (!_supported) return NotifyPermission.unsupported;
    return switch (web.Notification.permission) {
      'granted' => NotifyPermission.granted,
      'denied' => NotifyPermission.denied,
      _ => NotifyPermission.notAsked,
    };
  }

  Future<bool> request() async {
    if (!_supported) return false;
    try {
      final r = await web.Notification.requestPermission().toDart;
      return r.toDart == 'granted';
    } catch (_) {
      return false;
    }
  }

  Future<void> show(int id, String title, String body, Map<String, String> data) async {
    if (!_supported || web.Notification.permission != 'granted') return;
    try {
      final n = web.Notification(title, web.NotificationOptions(body: body, icon: 'icons/Icon-192.png', tag: '$id'));
      n.onclick = (web.Event _) {
        web.window.focus();
        n.close();
        _onOpen?.call(data);
      }.toJS;
    } catch (_) {}
  }

  /// Trình duyệt không cho mở trang cài đặt từ web; người dùng bật lại ở biểu tượng ổ khoá cạnh địa chỉ.
  Future<void> openSettings() async {}
}
