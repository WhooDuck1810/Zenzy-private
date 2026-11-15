import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/events/viewmodel/manage_requests_view_model.dart';

import '../fakes.dart';

void main() {
  late FakeEventRepository repo;
  late ManageRequestsViewModel vm;

  setUp(() async {
    repo = FakeEventRepository()
      ..people = [
        aParticipant('a', 'PENDING'),
        aParticipant('b', 'APPROVED'),
        aParticipant('c', 'REJECTED'),
        aParticipant('d', 'KICKED'),
      ];
    vm = ManageRequestsViewModel(repo, 'e1');
    await pumpEventQueue();
  });

  tearDown(() => vm.dispose());

  test('each tab shows its own group of people', () {
    expect(vm.state, isA<Ready<List<Participant>>>());
    expect(vm.tab, ParticipantTab.requests);
    expect(vm.visible.map((p) => p.user.id), ['a']);
    vm.selectTab(ParticipantTab.members);
    expect(vm.visible.map((p) => p.user.id), ['b']);
    vm.selectTab(ParticipantTab.history);
    expect(vm.visible.map((p) => p.user.id), ['c', 'd']);
  });

  test('selecting a tab notifies only when it changes', () {
    var count = 0;
    vm.addListener(() => count++);
    vm.selectTab(ParticipantTab.requests);
    expect(count, 0);
    vm.selectTab(ParticipantTab.members);
    expect(count, 1);
  });

  test('approve and decline decide the request, then reload', () async {
    final p = repo.people.first;
    repo.calls.clear();
    expect(await vm.approve(p), isTrue);
    expect(await vm.decline(p), isTrue);
    await pumpEventQueue();
    expect(repo.calls, containsAll(['decide:r_a:true', 'decide:r_a:false', 'participants:e1']));
  });

  test('remove kicks the member', () async {
    expect(await vm.remove(repo.people[1]), isTrue);
    expect(repo.calls, contains('kick:b'));
  });

  test('a failed action keeps the error and the current list', () async {
    repo.failWith = ApiException(403, 'FORBIDDEN', 'Not the host');
    expect(await vm.approve(repo.people.first), isFalse);
    expect(vm.error, isA<ApiException>());
    expect(vm.visible, hasLength(1));
  });

  test('shows the error when the list cannot be loaded', () async {
    repo.failWith = OfflineException();
    await vm.reload();
    expect(vm.state, isA<Failed<List<Participant>>>());
    expect(vm.visible, isEmpty);
  });
}
