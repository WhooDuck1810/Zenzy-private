import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/interests/interests.dart';
import 'package:zenzy_frontend/features/interests/viewmodel/interests_view_model.dart';

import '../auth/fakes.dart' show FakeAuthRepository;
import '../profile/profile_view_models_test.dart' show FakeAccountSession;

void main() {
  late FakeAuthRepository repo;
  late FakeAccountSession session;

  setUp(() {
    repo = FakeAuthRepository();
    session = FakeAccountSession(const Me(id: 'u1', username: 'minh', displayName: 'Minh', interests: ['coffee', 'retired_id']));
  });

  test('starts from the saved interests and drops ids the app does not know', () {
    final vm = InterestsViewModel(repo, session);
    expect(vm.selected, {'coffee'});
    vm.dispose();
  });

  test('toggles and saves in catalogue order, then updates the session', () async {
    final vm = InterestsViewModel(repo, session)
      ..toggle('football')
      ..toggle('coffee')
      ..toggle('programming')
      ..toggle('not_an_interest');
    expect(vm.selected, {'football', 'programming'});
    expect(await vm.save(), isTrue);
    expect(repo.calls.last, 'updateProfile:interests=football,programming');
    expect(session.me.value!.interests, ['football', 'programming']);
    vm.dispose();
  });

  test('keeps the error when saving fails', () async {
    repo.failOn['updateProfile'] = OfflineException();
    final vm = InterestsViewModel(repo, session);
    expect(await vm.save(), isFalse);
    expect(vm.error, isA<OfflineException>());
    expect(vm.busy, isFalse);
    vm.dispose();
  });

  test('the catalogue has the same 28 ids as the server', () {
    expect(interestIds, hasLength(28));
    expect(interestLabel('milk_tea'), 'Milk tea');
    expect(interestLabel('x'), 'x');
  });
}
