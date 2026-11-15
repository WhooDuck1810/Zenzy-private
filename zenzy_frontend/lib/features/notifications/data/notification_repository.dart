import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Thông báo (spec 4.5, COMP-09, UC-22): danh sách, đánh dấu đã đọc và bật/tắt từng loại.
class NotificationRepository {
  NotificationRepository(this._api);
  final Api _api;

  Future<Fetched<NotificationPage>> list() => _api.getCached('notifications', 'notifications', NotificationPage.fromJson);
  Future<void> readAll() => _api.call('POST', 'notifications/read-all');
  Future<void> read(String id) => _api.call('PATCH', 'notifications/$id', json: {'read': true});
  Future<Map<String, bool>> settings() async => boolMap(await _api.get('me/notification-settings'));
  Future<Map<String, bool>> setSetting(String type, bool on) async => boolMap(await _api.send('PUT', 'me/notification-settings', json: {type: on}));
}
