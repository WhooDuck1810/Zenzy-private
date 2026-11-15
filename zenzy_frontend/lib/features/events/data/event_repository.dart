import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Sự kiện (spec 4.5, COMP-05): nguồn dữ liệu duy nhất mà các ViewModel sự kiện
/// làm việc cùng. Bọc REST API và bộ nhớ đệm offline; không biết gì về giao diện.
class EventRepository {
  EventRepository(this._api);
  final Api _api;

  /// Idempotency key mới cho một thao tác ghi có thể thử lại (NFR-06).
  String newKey() => Api.newKey();

  Future<Event> detail(String id) async => Event.fromJson(await _api.get('events/$id'));

  /// Sự kiện tôi tổ chức và đã tham gia; mất mạng thì trả bản đã lưu (NFR-05).
  Future<Fetched<MyEvents>> mine() => _api.getCached('my_events', 'me/events', MyEvents.fromJson);

  /// [key] được giữ qua các lần thử lại để không bao giờ tạo trùng (SEQ-03).
  Future<Event> create(Map<String, dynamic> fields, String key) async =>
      Event.fromJson(await _api.send('POST', 'events', json: fields, key: key));

  Future<Event> update(String id, Map<String, dynamic> fields) async =>
      Event.fromJson(await _api.send('PATCH', 'events/$id', json: fields));

  Future<Event> cancel(String id, String? reason) async =>
      Event.fromJson(await _api.send('POST', 'events/$id/cancel', json: {'reason': reason}));

  Future<List<Participant>> participants(String id, {String? status}) async =>
      Paged.fromJson(await _api.get('events/$id/participants', {'status': status}), Participant.fromJson).items;

  Future<void> join(String id, String key) => _api.call('POST', 'events/$id/requests', key: key);

  Future<void> decide(String id, String requestId, bool approve) =>
      _api.call('PATCH', 'events/$id/requests/$requestId', json: {'status': approve ? 'APPROVED' : 'REJECTED'});

  Future<void> withdraw(String id) => _api.call('DELETE', 'events/$id/requests/me');

  Future<void> kick(String id, String userId) => _api.call('DELETE', 'events/$id/members/$userId');
}
