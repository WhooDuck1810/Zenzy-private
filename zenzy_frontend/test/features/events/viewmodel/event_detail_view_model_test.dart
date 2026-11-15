import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/data/realtime.dart';
import 'package:zenzy_frontend/features/events/viewmodel/event_detail_view_model.dart';

import '../fakes.dart';

void main() {
  late FakeEventRepository repo;
  late StreamController<RtEvent> realtime;
  late EventDetailViewModel vm;

  setUp(() {
    repo = FakeEventRepository();
    realtime = StreamController<RtEvent>.broadcast();
  });

  tearDown(() async {
    vm.dispose();
    await realtime.close();
  });

  Future<void> open() async {
    vm = EventDetailViewModel(repo, realtime.stream, 'e1');
    await pumpEventQueue();
  }

  test('loads the event and its participants', () async {
    repo.people = [aParticipant('a', 'APPROVED'), aParticipant('b', 'PENDING'), aParticipant('c', 'PENDING')];
    vm = EventDetailViewModel(repo, realtime.stream, 'e1');
    expect(vm.state, isA<Loading<Event>>());
    await pumpEventQueue();
    expect(vm.state, isA<Ready<Event>>());
    expect(vm.approved.map((p) => p.user.id), ['a']);
    expect(vm.pendingCount, 2);
  });

  test('shows the error when the event cannot be loaded', () async {
    repo.failWith = OfflineException();
    await open();
    expect(vm.state, isA<Failed<Event>>());
  });

  test('isHost and isActive describe the event', () {
    vm = EventDetailViewModel(repo, realtime.stream, 'e1');
    expect(EventDetailViewModel.isHost(anEvent(myStatus: 'HOST')), isTrue);
    expect(EventDetailViewModel.isHost(anEvent(myStatus: 'APPROVED')), isFalse);
    expect(EventDetailViewModel.isActive(anEvent(status: 'FULL')), isTrue);
    expect(EventDetailViewModel.isActive(anEvent(status: 'CANCELLED')), isFalse);
  });

  test('join succeeds, reloads, and uses a new key next time', () async {
    await open();
    repo.calls.clear();
    expect(await vm.join(), isTrue);
    expect(vm.error, isNull);
    expect(vm.busy, isFalse);
    await pumpEventQueue();
    expect(repo.calls, containsAll(['join:e1', 'detail:e1', 'participants:e1']));
    await vm.join();
    expect(repo.keys[0], isNot(repo.keys[1]));
  });

  test('a failed join keeps the same key for the retry (NFR-06)', () async {
    await open();
    repo.failWith = OfflineException();
    expect(await vm.join(), isFalse);
    expect(vm.error, isA<OfflineException>());
    repo.failWith = null;
    expect(await vm.join(), isTrue);
    expect(repo.keys[0], repo.keys[1]);
  });

  test('is busy while an action runs and ignores a second tap', () async {
    await open();
    final first = vm.join();
    expect(vm.busy, isTrue);
    expect(await vm.join(), isFalse);
    expect(await first, isTrue);
    expect(repo.calls.where((c) => c == 'join:e1'), hasLength(1));
  });

  test('withdraw calls the repository', () async {
    await open();
    expect(await vm.withdraw(), isTrue);
    expect(repo.calls, contains('withdraw:e1'));
  });

  test('cancel trims the reason and sends null when it is blank', () async {
    await open();
    await vm.cancel('  rain  ');
    await vm.cancel('   ');
    expect(repo.calls, containsAll(['cancel:e1:rain', 'cancel:e1:null']));
  });

  test('reloads when the server says this event changed', () async {
    await open();
    repo.calls.clear();
    realtime.add(const EventChanged('other', null));
    await pumpEventQueue();
    expect(repo.calls, isEmpty);
    realtime.add(const EventChanged('e1', 'FULL'));
    await pumpEventQueue();
    expect(repo.calls, containsAll(['detail:e1', 'participants:e1']));
  });

  test('notifies listeners when state changes', () async {
    vm = EventDetailViewModel(repo, realtime.stream, 'e1');
    var count = 0;
    vm.addListener(() => count++);
    await pumpEventQueue();
    expect(count, greaterThan(0));
  });
}
