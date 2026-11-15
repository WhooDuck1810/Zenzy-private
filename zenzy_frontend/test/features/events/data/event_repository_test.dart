import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/features/events/data/event_repository.dart';

import '../../../support/fake_api.dart';

const _eventJson = {
  'id': 'e1',
  'host_id': 'u1',
  'title': 'Pickup',
  'type': 'SPORTS',
  'latitude': 10.8,
  'longitude': 106.7,
  'start_time': '2026-11-20T10:00:00.000Z',
  'end_time': '2026-11-20T12:00:00.000Z',
  'status': 'OPEN',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  late EventRepository repo;

  setUp(() {
    api = FakeApi();
    repo = EventRepository(api);
  });

  test('detail reads one event', () async {
    api.response = _eventJson;
    final e = await repo.detail('e1');
    expect(api.sent.single.method, 'GET');
    expect(api.sent.single.path, 'events/e1');
    expect(e.title, 'Pickup');
  });

  test('create posts the fields with the idempotency key (SEQ-03)', () async {
    api.response = _eventJson;
    final e = await repo.create({'title': 'Pickup'}, 'k1');
    final s = api.sent.single;
    expect((s.method, s.path, s.key), ('POST', 'events', 'k1'));
    expect(s.json, {'title': 'Pickup'});
    expect(e.id, 'e1');
  });

  test('update patches the event', () async {
    api.response = _eventJson;
    await repo.update('e1', {'title': 'New'});
    expect((api.sent.single.method, api.sent.single.path), ('PATCH', 'events/e1'));
  });

  test('cancel sends the reason', () async {
    api.response = {..._eventJson, 'status': 'CANCELLED'};
    final e = await repo.cancel('e1', 'rain');
    expect((api.sent.single.method, api.sent.single.path), ('POST', 'events/e1/cancel'));
    expect(api.sent.single.json, {'reason': 'rain'});
    expect(e.status, 'CANCELLED');
  });

  test('participants parses the page and passes the status filter', () async {
    api.response = {
      'items': [
        {'request_id': 'r1', 'status': 'PENDING', 'user': {'id': 'u2', 'username': 'lan'}},
      ],
    };
    final list = await repo.participants('e1', status: 'PENDING');
    expect(api.sent.single.path, 'events/e1/participants');
    expect(api.sent.single.query, {'status': 'PENDING'});
    expect(list.single.user.username, 'lan');
  });

  test('join sends the idempotency key', () async {
    await repo.join('e1', 'k2');
    final s = api.sent.single;
    expect((s.method, s.path, s.key), ('POST', 'events/e1/requests', 'k2'));
  });

  test('decide approves or rejects a request', () async {
    await repo.decide('e1', 'r1', true);
    await repo.decide('e1', 'r1', false);
    expect(api.sent[0].path, 'events/e1/requests/r1');
    expect(api.sent[0].method, 'PATCH');
    expect(api.sent[0].json, {'status': 'APPROVED'});
    expect(api.sent[1].json, {'status': 'REJECTED'});
  });

  test('withdraw and kick delete the right resources', () async {
    await repo.withdraw('e1');
    await repo.kick('e1', 'u9');
    expect((api.sent[0].method, api.sent[0].path), ('DELETE', 'events/e1/requests/me'));
    expect((api.sent[1].method, api.sent[1].path), ('DELETE', 'events/e1/members/u9'));
  });

  test('mine returns fresh data when online', () async {
    api.response = {
      'hosted': [_eventJson],
      'joined': <Object>[],
    };
    final f = await repo.mine();
    expect(api.sent.single.path, 'me/events');
    expect(f.offline, isFalse);
    expect(f.value.hosted.single.id, 'e1');
    expect(f.value.joined, isEmpty);
  });

  test('server errors pass through to the caller', () async {
    api.failWith = ApiException(409, 'EVENT_LIMIT', 'Too many events');
    await expectLater(repo.create({}, 'k'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'EVENT_LIMIT')));
  });

  test('newKey gives a different key each time', () {
    expect(repo.newKey(), isNot(repo.newKey()));
  });
}
