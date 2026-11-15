import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/data/token_store.dart';
import 'package:zenzy_frontend/features/events/data/event_repository.dart';

Event anEvent({String id = 'e1', String status = 'OPEN', String? myStatus, bool isLive = false, int? max}) => Event(
      id: id,
      hostId: 'host',
      title: 'Pickup football',
      type: 'SPORTS',
      description: 'Bring water',
      latitude: 10.8,
      longitude: 106.7,
      placeName: 'Riverside Courts',
      startTime: '2026-11-20T10:00:00.000Z',
      endTime: '2026-11-20T12:00:00.000Z',
      isLive: isLive,
      maxParticipants: max,
      audience: 'CLOSE_FRIENDS',
      status: status,
      myStatus: myStatus,
    );

Participant aParticipant(String userId, String status) => Participant(
      requestId: 'r_$userId',
      user: PublicUser(id: userId, username: userId, displayName: userId.toUpperCase()),
      status: status,
    );

/// Repository giả: ghi lại các lần gọi và trả dữ liệu dựng sẵn, không chạm tới mạng.
class FakeEventRepository implements EventRepository {
  Event event = anEvent();
  List<Participant> people = const [];
  MyEvents myEvents = const MyEvents([], []);
  bool mineOffline = false;

  /// Lỗi ném ra ở lần gọi kế tiếp của một thao tác ghi hoặc đọc; null thì thành công.
  Object? failWith;

  final calls = <String>[];
  final keys = <String>[];
  Map<String, dynamic>? lastFields;
  int _keyCount = 0;

  void _maybeFail() {
    final e = failWith;
    if (e != null) throw e;
  }

  @override
  String newKey() => 'key${++_keyCount}';

  @override
  Future<Event> detail(String id) async {
    calls.add('detail:$id');
    _maybeFail();
    return event;
  }

  @override
  Future<Fetched<MyEvents>> mine() async {
    calls.add('mine');
    _maybeFail();
    return Fetched(myEvents, offline: mineOffline);
  }

  @override
  Future<Event> create(Map<String, dynamic> fields, String key) async {
    calls.add('create');
    keys.add(key);
    lastFields = fields;
    _maybeFail();
    return event;
  }

  @override
  Future<Event> update(String id, Map<String, dynamic> fields) async {
    calls.add('update:$id');
    lastFields = fields;
    _maybeFail();
    return event;
  }

  @override
  Future<Event> cancel(String id, String? reason) async {
    calls.add('cancel:$id:$reason');
    _maybeFail();
    return event;
  }

  @override
  Future<List<Participant>> participants(String id, {String? status}) async {
    calls.add('participants:$id');
    _maybeFail();
    return people;
  }

  @override
  Future<void> join(String id, String key) async {
    calls.add('join:$id');
    keys.add(key);
    _maybeFail();
  }

  @override
  Future<void> decide(String id, String requestId, bool approve) async {
    calls.add('decide:$requestId:$approve');
    _maybeFail();
  }

  @override
  Future<void> withdraw(String id) async {
    calls.add('withdraw:$id');
    _maybeFail();
  }

  @override
  Future<void> kick(String id, String userId) async {
    calls.add('kick:$userId');
    _maybeFail();
  }
}

/// Một request mà [FakeApi] đã nhận.
class Sent {
  Sent(this.method, this.path, this.query, this.json, this.key);
  final String method;
  final String path;
  final Map<String, dynamic>? query;
  final Object? json;
  final String? key;
}

/// Api giả: không gọi mạng, trả [response] cho mọi request và ghi lại request đã nhận.
class FakeApi extends Api {
  FakeApi() : super('http://test.local/v1', TokenStore());

  final sent = <Sent>[];
  dynamic response;
  Object? failWith;

  @override
  Future<dynamic> raw(String method, String path, {Map<String, dynamic>? query, Object? json, String? idempotencyKey}) async {
    sent.add(Sent(method, path, query, json, idempotencyKey));
    final e = failWith;
    if (e != null) throw e;
    return response;
  }
}
