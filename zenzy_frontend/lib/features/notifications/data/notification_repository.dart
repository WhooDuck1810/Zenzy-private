import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Thông báo (spec 4.5, COMP-09, UC-22): danh sách, đánh dấu đã đọc và bật/tắt từng loại.
class NotificationRepository {
  NotificationRepository(this._api);
  final Api _api;

  Future<Fetched<NotificationPage>> list() => _api.getCached('notifications', 'notifications', NotificationPage.fromJson);
  Future<void> readAll() => _api.call('POST', 'notifications/read-all');
  Future<void> read(String id) => _api.call('PATCH', 'notifications/$id', json: {'read': true});
  /// Cài đặt bật/tắt theo loại đã biết gần nhất; banner và thông báo của app cũng theo cài đặt này.
  Map<String, bool> knownSettings = const {};

  /// Loại [type] còn bật (chưa tải được cài đặt thì coi như bật, giống mặc định của server).
  bool enabled(String type) => knownSettings[type] ?? true;

  Future<Map<String, bool>> settings() async => knownSettings = boolMap(await _api.get('me/notification-settings'));
  Future<Map<String, bool>> setSetting(String type, bool on) async =>
      knownSettings = boolMap(await _api.send('PUT', 'me/notification-settings', json: {type: on}));

  /// Đăng ký / gỡ token đẩy FCM của máy này (spec 5.3.9).
  Future<void> registerDevice(String token) => _api.call('PUT', 'me/device-tokens', json: {'token': token, 'platform': 'ANDROID'});
  Future<void> unregisterDevice(String token) => _api.call('DELETE', 'me/device-tokens', json: {'token': token});
}
