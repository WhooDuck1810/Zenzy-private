import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/features/events/viewmodel/create_event_view_model.dart';

import '../fakes.dart';

void main() {
  final now = DateTime(2026, 11, 15, 9, 0);
  late FakeEventRepository repo;
  late CreateEventViewModel vm;

  CreateEventViewModel create({bool live = true, String? editingId}) => CreateEventViewModel(
        repo,
        editingId: editingId,
        live: live,
        latitude: 10.8,
        longitude: 106.7,
        now: () => now,
      );

  setUp(() => repo = FakeEventRepository());
  tearDown(() => vm.dispose());

  group('validation', () {
    test('title must be 3 to 80 characters', () {
      vm = create();
      expect(vm.titleValid, isFalse);
      expect(vm.showTitleError, isFalse, reason: 'no error before the user types');
      vm.setTitle('ab');
      expect(vm.showTitleError, isTrue);
      vm.setTitle('  abc  ');
      expect(vm.titleValid, isTrue);
      vm.setTitle('x' * 81);
      expect(vm.titleValid, isFalse);
    });

    test('maximum participants is empty or 1 to 1000', () {
      vm = create();
      expect(vm.maxValid, isTrue);
      expect(vm.maxParticipants, isNull);
      vm.setMaxText('0');
      expect(vm.maxValid, isFalse);
      vm.setMaxText('1001');
      expect(vm.maxValid, isFalse);
      vm.setMaxText('25');
      expect(vm.maxValid, isTrue);
      expect(vm.maxParticipants, 25);
    });

    test('a scheduled event must end after it starts; a live pin has no such rule', () {
      vm = create(live: false);
      expect(vm.start, DateTime(2026, 11, 16, 17, 0));
      expect(vm.end, DateTime(2026, 11, 16, 18, 30));
      expect(vm.timesValid, isTrue);
      vm.setEnd(vm.start);
      expect(vm.timesValid, isFalse);
      vm.setLive(true);
      expect(vm.timesValid, isTrue);
    });

    test('submit does nothing while the form is invalid', () async {
      vm = create();
      expect(vm.canSubmit, isFalse);
      expect(await vm.submit(), isNull);
      expect(repo.calls, isEmpty);
    });
  });

  group('event photo', () {
    test('an edit sends the photo only when the user changed it, so it is never wiped by accident', () async {
      vm = create(editingId: 'e1');
      await pumpEventQueue();
      expect(vm.payload.containsKey('cover_url'), isFalse);
      vm.startCoverUpload();
      vm.finishCoverUpload(null);
      expect(vm.payload.containsKey('cover_url'), isFalse, reason: 'cancelled');
      vm.startCoverUpload();
      vm.finishCoverUpload('big', 'small');
      expect((vm.payload['cover_url'], vm.payload['thumb_url']), ('big', 'small'));
      vm.removeCover();
      expect(vm.payload.containsKey('cover_url'), isTrue);
      expect((vm.payload['cover_url'], vm.payload['thumb_url']), (null, null));
    });

    test('cannot post while the photo is still uploading', () {
      vm = create()..setTitle('Basketball');
      vm.startCoverUpload();
      expect(vm.canSubmit, isFalse);
      vm.finishCoverUpload('big');
      expect(vm.canSubmit, isTrue);
    });
  });

  group('payload', () {
    test('a live pin ends after the chosen duration, in UTC', () {
      vm = create()
        ..setTitle(' Coffee ')
        ..setType(2)
        ..setDurationHours(4)
        ..setEveryone(false)
        ..setMaxText('8')
        ..setDescription(' hi ')
        ..setPlaceName(' Cafe ')
        ..setLocation(11.0, 107.0);
      final p = vm.payload;
      expect(p['title'], 'Coffee');
      expect(p['type'], 'STUDY');
      expect(p['description'], 'hi');
      expect(p['place_name'], 'Cafe');
      expect((p['latitude'], p['longitude']), (11.0, 107.0));
      expect(p['audience'], 'CLOSE_FRIENDS');
      expect(p['max_participants'], 8);
      expect(p['end_time'], now.toUtc().add(const Duration(hours: 4)).toIso8601String());
      expect(p.containsKey('start_time'), isFalse);
    });

    test('a scheduled event sends start and end in UTC', () {
      vm = create(live: false)
        ..setStart(DateTime(2026, 12, 1, 8, 0))
        ..setEnd(DateTime(2026, 12, 1, 10, 0));
      final p = vm.payload;
      expect(p['start_time'], DateTime(2026, 12, 1, 8, 0).toUtc().toIso8601String());
      expect(p['end_time'], DateTime(2026, 12, 1, 10, 0).toUtc().toIso8601String());
      expect(p['audience'], 'EVERYONE');
      expect(p['max_participants'], isNull);
    });
  });

  group('submit', () {
    test('creates the event and returns it', () async {
      vm = create()..setTitle('Coffee');
      var notified = 0;
      vm.addListener(() => notified++);
      final saved = await vm.submit();
      expect(saved?.id, 'e1');
      expect(repo.calls, ['create']);
      expect(repo.lastFields?['title'], 'Coffee');
      expect(vm.busy, isFalse);
      expect(vm.error, isNull);
      expect(notified, greaterThanOrEqualTo(2));
    });

    test('a failed create keeps the input and retries with the same key (SEQ-03)', () async {
      vm = create()..setTitle('Coffee');
      repo.failWith = OfflineException();
      expect(await vm.submit(), isNull);
      expect(vm.error, isA<OfflineException>());
      expect(vm.title, 'Coffee');
      repo.failWith = null;
      expect(await vm.submit(), isNotNull);
      expect(repo.keys[0], repo.keys[1]);
    });

    test('a successful create uses a new key for the next event', () async {
      vm = create()..setTitle('Coffee');
      await vm.submit();
      await vm.submit();
      expect(repo.keys[0], isNot(repo.keys[1]));
    });

    test('a server rejection is kept as the error', () async {
      vm = create()..setTitle('Coffee');
      repo.failWith = ApiException(422, 'BANNED_KEYWORD', 'Banned word');
      await vm.submit();
      expect((vm.error as ApiException).code, 'BANNED_KEYWORD');
    });
  });

  group('editing', () {
    test('fills the form from the existing event and saves with update', () async {
      repo.event = anEvent(max: 12);
      vm = create(editingId: 'e1');
      expect(vm.editing, isTrue);
      await pumpEventQueue();
      expect(vm.title, 'Pickup football');
      expect(vm.description, 'Bring water');
      expect(vm.placeName, 'Riverside Courts');
      expect(vm.typeIndex, 1);
      expect(vm.everyone, isFalse);
      expect(vm.maxText, '12');
      expect(vm.live, isFalse);
      expect(vm.start, DateTime.parse('2026-11-20T10:00:00.000Z').toLocal());
      expect(await vm.submit(), isNotNull);
      expect(repo.calls, ['detail:e1', 'update:e1']);
      expect(repo.lastFields?.containsKey('start_time'), isTrue);
    });

    test('keeps an empty form when the event cannot be loaded', () async {
      repo.failWith = OfflineException();
      vm = create(editingId: 'e1');
      await pumpEventQueue();
      expect(vm.title, '');
    });
  });
}
