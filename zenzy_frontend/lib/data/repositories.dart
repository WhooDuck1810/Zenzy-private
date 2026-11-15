

import 'api.dart';
import 'models.dart';

// Repository (spec 4.5): mỗi miền một lớp, là nguồn dữ liệu duy nhất mà màn hình làm việc cùng.
// Bọc REST API và bộ nhớ đệm offline. Các miền đã chuyển sang MVVM nằm ở lib/features/<tên>/data.

class UserRepository {
  UserRepository(this.api);
  final Api api;
  Future<UserProfile> profile(String id) async => UserProfile.fromJson(await api.get('users/$id'));
  Future<List<UserProfile>> search(String username) async =>
      Paged.fromJson(await api.get('users', {'username': username}), UserProfile.fromJson).items;
}

class FriendRepository {
  FriendRepository(this.api);
  final Api api;
  Future<Fetched<Paged<FriendItem>>> friends([String status = 'ACCEPTED']) =>
      api.getCached('friends_$status', 'friends', (j) => Paged.fromJson(j, FriendItem.fromJson), {'status': status});
  Future<void> request(String userId) => api.call('POST', 'friends/requests', json: {'receiver_id': userId});
  Future<void> respond(String requestId, bool accept) =>
      api.call('PATCH', 'friends/requests/$requestId', json: {'action': accept ? 'ACCEPT' : 'REJECT'});
  Future<void> remove(String userId) => api.call('DELETE', 'friends/$userId');
  Future<void> setClose(String userId, bool close) => api.call('PUT', 'friends/$userId/close', json: {'close': close});
  Future<List<BlockItem>> blocks() async => Paged.fromJson(await api.get('blocks'), BlockItem.fromJson).items;
  Future<void> block(String userId) => api.call('POST', 'blocks', json: {'user_id': userId});
  Future<void> unblock(String userId) => api.call('DELETE', 'blocks/$userId');
}

class ShopRepository {
  ShopRepository(this.api);
  final Api api;
  Future<Shop> detail(String id) async => Shop.fromJson(await api.get('shops/$id'));
  Future<List<Shop>> mine() async => Paged.fromJson(await api.get('me/shops'), Shop.fromJson).items;
  Future<Shop> create(Map<String, dynamic> fields) async => Shop.fromJson(await api.send('POST', 'shops', json: fields));
  Future<Shop> update(String id, Map<String, dynamic> fields) async => Shop.fromJson(await api.send('PATCH', 'shops/$id', json: fields));
  Future<List<Deal>> deals(String id, {String status = 'ACTIVE'}) async =>
      Paged.fromJson(await api.get('shops/$id/deals', {'status': status}), Deal.fromJson).items;
  Future<Deal> createDeal(String id, String title, String discount, String? start, String end) async => Deal.fromJson(
      await api.send('POST', 'shops/$id/deals', json: {'title': title, 'discount': discount, 'start_time': start, 'end_time': end}));
  Future<Deal> endDeal(String id, String dealId) async =>
      Deal.fromJson(await api.send('PATCH', 'shops/$id/deals/$dealId', json: {'status': 'CANCELLED'}));
}

class NotificationRepository {
  NotificationRepository(this.api);
  final Api api;
  Future<Fetched<NotificationPage>> list() => api.getCached('notifications', 'notifications', NotificationPage.fromJson);
  Future<void> readAll() => api.call('POST', 'notifications/read-all');
  Future<void> read(String id) => api.call('PATCH', 'notifications/$id', json: {'read': true});
  Future<Map<String, bool>> settings() async => boolMap(await api.get('me/notification-settings'));
  Future<Map<String, bool>> setSetting(String type, bool on) async => boolMap(await api.send('PUT', 'me/notification-settings', json: {type: on}));
}

class ReportRepository {
  ReportRepository(this.api);
  final Api api;
  Future<ReportResult> report(String targetType, String targetId, String reason, String note) async => ReportResult.fromJson(await api.send(
      'POST', 'reports',
      json: {'target_type': targetType, 'target_id': targetId, 'reason': reason, 'note': note}, key: Api.newKey()));
}
