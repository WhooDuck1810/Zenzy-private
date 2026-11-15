import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/events/viewmodel/event_list_view_model.dart';

import '../fakes.dart';

void main() {
  late FakeEventRepository repo;
  late EventListViewModel vm;

  setUp(() {
    repo = FakeEventRepository()..myEvents = MyEvents([anEvent(id: 'h1')], [anEvent(id: 'j1'), anEvent(id: 'j2')]);
  });

  tearDown(() => vm.dispose());

  test('starts loading, then shows hosted events first', () async {
    vm = EventListViewModel(repo);
    expect(vm.state, isA<Loading<MyEvents>>());
    expect(vm.visible, isEmpty);
    await pumpEventQueue();
    expect(vm.state, isA<Ready<MyEvents>>());
    expect(vm.visible.map((e) => e.id), ['h1']);
    expect(vm.offline, isFalse);
  });

  test('the Joined tab shows joined events', () async {
    vm = EventListViewModel(repo);
    await pumpEventQueue();
    var count = 0;
    vm.addListener(() => count++);
    vm.selectTab(MyEventsTab.joined);
    vm.selectTab(MyEventsTab.joined);
    expect(count, 1);
    expect(vm.visible.map((e) => e.id), ['j1', 'j2']);
  });

  test('marks cached data as offline (NFR-05)', () async {
    repo.mineOffline = true;
    vm = EventListViewModel(repo);
    await pumpEventQueue();
    expect(vm.offline, isTrue);
    expect(offlineStatus.value, isTrue);
  });

  test('shows the error, then recovers on reload', () async {
    repo.failWith = OfflineException();
    vm = EventListViewModel(repo);
    await pumpEventQueue();
    expect(vm.state, isA<Failed<MyEvents>>());
    repo.failWith = null;
    await vm.reload();
    expect(vm.state, isA<Ready<MyEvents>>());
  });
}
