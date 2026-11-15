import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/privacy/viewmodel/privacy_view_model.dart';

import '../map/fakes.dart';

FriendItem _friend(String id) =>
    FriendItem(requestId: 'r_$id', user: PublicUser(id: id, username: id, displayName: id.toUpperCase()), status: 'ACCEPTED');

void main() {
  final now = DateTime.utc(2026, 11, 15, 9);
  late FakePrivacyRepository repo;
  late FakePrivacyStore store;
  late FakeFriendRepository friends;
  late FakeLocationService location;
  late PrivacyViewModel vm;

  setUp(() {
    repo = FakePrivacyRepository();
    store = FakePrivacyStore();
    friends = FakeFriendRepository();
    location = FakeLocationService();
  });
  tearDown(() => vm.dispose());

  Future<void> open() async {
    vm = PrivacyViewModel(repo, store, friends, location, now: () => now);
    await pumpEventQueue();
  }

  test('refreshes the settings, the friends and the permission when opened', () async {
    repo.current = const Privacy(sharingEnabled: true, audience: 'CLOSE_FRIENDS', hiddenFrom: ['b']);
    friends.items = [_friend('a'), _friend('b')];
    location.permission = false;
    await open();
    expect(vm.privacy.audience, 'CLOSE_FRIENDS');
    expect(vm.friends, hasLength(2));
    expect(vm.hiddenFriends.map((f) => f.user.id), ['b']);
    expect(vm.hasPermission, isFalse);
    expect(vm.ghost, isFalse);
  });

  test('keeps what it has when the refresh fails', () async {
    repo.failGet = OfflineException();
    friends.failWith = OfflineException();
    await open();
    expect(vm.privacy.sharingEnabled, isTrue);
    expect(vm.friends, isEmpty);
  });

  test('Ghost Mode is saved and applied (SEQ-02)', () async {
    await open();
    repo.afterUpdate = const Privacy(ghostMode: true);
    var count = 0;
    vm.addListener(() => count++);
    expect(await vm.setGhostMode(true), PrivacySaveOutcome.saved);
    expect(repo.updates, [
      {'ghost_mode': true},
    ]);
    expect(store.privacy.value.ghostMode, isTrue);
    expect(vm.ghost, isTrue);
    expect(vm.busy, isFalse);
    expect(count, greaterThanOrEqualTo(2));
  });

  test('turning sharing on also leaves Ghost Mode', () async {
    await open();
    expect(await vm.setSharing(true), PrivacySaveOutcome.saved);
    expect(repo.updates.single, {'sharing_enabled': true, 'ghost_mode': false});
  });

  test('a user under 16 is sent to guardian consent before sharing (NFR-20)', () async {
    repo.current = const Privacy(guardianConsentRequired: true);
    await open();
    expect(await vm.setSharing(true), PrivacySaveOutcome.guardianConsentRequired);
    expect(repo.updates, isEmpty);
    expect(await vm.setSharing(false), PrivacySaveOutcome.saved, reason: 'turning it off is always allowed');
  });

  test('the server can also ask for guardian consent', () async {
    await open();
    repo.failUpdate = ApiException(403, 'GUARDIAN_CONSENT_REQUIRED', 'Consent');
    expect(await vm.setSharing(true), PrivacySaveOutcome.guardianConsentRequired);
    expect(vm.error, isNull);
  });

  test('audience, precise, discoverable and hidden list', () async {
    await open();
    await vm.setAudience('CLOSE_FRIENDS');
    await vm.setPrecise(false);
    await vm.setDiscoverable(false);
    await vm.setHiddenFrom({'a', 'b'});
    expect(repo.updates, [
      {'audience': 'CLOSE_FRIENDS'},
      {'precise': false},
      {'discoverable': false},
      {
        'hidden_from': ['a', 'b'],
      },
    ]);
  });

  test('setDuration shares until now + N hours, or until turned off', () async {
    await open();
    await vm.setDuration(1);
    expect(repo.updates[0], {'share_until': '2026-11-15T17:00:00.000Z', 'sharing_enabled': true});
    await vm.setDuration(3);
    expect(repo.updates[1], {'share_until': null, 'sharing_enabled': true});
  });

  test('durationIndex matches the time left', () async {
    await open();
    expect(vm.durationIndex, 3, reason: 'no end time: until off');
    for (final (hours, index) in [(1, 0), (8, 1), (24, 2), (72, 3)]) {
      store.setPrivacy(Privacy(sharingEnabled: true, shareUntil: now.add(Duration(hours: hours)).toIso8601String()));
      expect(vm.durationIndex, index, reason: '$hours h left');
    }
  });

  test('Ghost Mode locks the sharing settings but not Ghost Mode itself or search visibility', () async {
    repo.current = const Privacy(ghostMode: true);
    await open();
    expect(await vm.setSharing(true), PrivacySaveOutcome.ignored);
    expect(await vm.setAudience('FRIENDS'), PrivacySaveOutcome.ignored);
    expect(await vm.setDuration(0), PrivacySaveOutcome.ignored);
    expect(await vm.setPrecise(false), PrivacySaveOutcome.ignored);
    expect(repo.updates, isEmpty);
    expect(await vm.setDiscoverable(false), PrivacySaveOutcome.saved);
    expect(await vm.setGhostMode(false), PrivacySaveOutcome.saved);
  });

  test('a failed save keeps the old settings and the error', () async {
    await open();
    repo.failUpdate = OfflineException();
    expect(await vm.setGhostMode(true), PrivacySaveOutcome.failed);
    expect(vm.error, isA<OfflineException>());
    expect(vm.ghost, isFalse);
  });

  test('a second save while one is running is ignored', () async {
    await open();
    final first = vm.setGhostMode(true);
    expect(vm.busy, isTrue);
    expect(await vm.setPrecise(false), PrivacySaveOutcome.ignored);
    expect(await first, PrivacySaveOutcome.saved);
    expect(repo.updates, hasLength(1));
  });

  test('requestPermission asks the system and remembers the answer', () async {
    location.permission = false;
    await open();
    expect(await vm.requestPermission(), isTrue);
    expect(vm.hasPermission, isTrue);
    location.grantOnRequest = false;
    expect(await vm.requestPermission(), isFalse);
    expect(vm.hasPermission, isFalse);
  });

  test('redraws when the settings change elsewhere', () async {
    await open();
    var count = 0;
    vm.addListener(() => count++);
    store.setPrivacy(const Privacy(ghostMode: true));
    expect(count, 1);
  });
}
