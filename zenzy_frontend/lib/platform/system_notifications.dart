// Thông báo của hệ điều hành (khay thông báo Android, Notification của trình duyệt) và quyền hiện chúng.
//   class SystemNotifications {
//     Future<void> init(void Function(Map<String, String> data) onOpen);
//     Future<Map<String, String>?> launchData();   // app được mở bằng cách bấm một thông báo
//     Future<NotifyPermission> permission();
//     Future<bool> request();
//     Future<void> show(int id, String title, String body, Map<String, String> data);
//     Future<void> openSettings();
//   }
// Android/iOS: flutter_local_notifications. Web: Notification API của trình duyệt (chỉ khi tab đang mở).
export 'system_notifications_io.dart' if (dart.library.js_interop) 'system_notifications_web.dart';
export 'notify_permission.dart';
