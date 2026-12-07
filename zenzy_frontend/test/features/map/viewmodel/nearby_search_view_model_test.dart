import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/map/viewmodel/nearby_view_model.dart';
import 'package:zenzy_frontend/features/map/viewmodel/search_view_model.dart';

import '../fakes.dart';

const _hit = SearchHit(type: 'SHOP', id: 's1', name: 'Cafe', latitude: 10.8, longitude: 106.7);
const _person = UserProfile(user: PublicUser(id: 'u2', username: 'lan', displayName: 'Lan'));

void main() {
  late FakeMapRepository repo;
  late FakeLocationService location;

  setUp(() {
    repo = FakeMapRepository();
    location = FakeLocationService();
  });

  group('NearbyViewModel', () {
    late FakePrivacyStore privacy;
    late FakePrivacyRepository privacyRepo;
    late NearbyViewModel vm;

    setUp(() {
      privacy = FakePrivacyStore();
      privacyRepo = FakePrivacyRepository();
    });
    tearDown(() => vm.dispose());

    Future<void> open() async {
      vm = NearbyViewModel(repo, location, privacy, privacyRepo);
      await pumpEventQueue();
    }

    test('loads only friends around the device, nearest first', () async {
      repo.nearbyData = Nearby(friends: [aFriend('far', lat: 10.9), aFriend('near', lat: 10.801)]);
      vm = NearbyViewModel(repo, location, privacy, privacyRepo);
      expect(vm.phase, NearbyPhase.loading);
      expect(vm.friends, isEmpty);
      await pumpEventQueue();
      expect(repo.calls, ['nearby:10.8,106.7:friends']);
      expect(vm.phase, NearbyPhase.ready);
      expect(vm.friends.map((f) => f.user.id), ['near', 'far']);
      expect(vm.distanceTo(vm.friends.first), closeTo(111, 2));
      expect(vm.offline, isFalse);
    });

    test('shows the error, then recovers on reload', () async {
      repo.failWith = OfflineException();
      await open();
      expect(vm.phase, NearbyPhase.failed);
      repo
        ..failWith = null
        ..nearbyOffline = true;
      await vm.reload();
      expect(vm.phase, NearbyPhase.ready);
      expect(vm.offline, isTrue);
    });

    test('Ghost Mode hides the list whatever was loaded', () async {
      await open();
      var count = 0;
      vm.addListener(() => count++);
      privacy.setPrivacy(const Privacy(ghostMode: true));
      expect(vm.phase, NearbyPhase.ghost);
      expect(count, 1);
    });

    test('leaveGhostMode turns it off and reloads (UC-07)', () async {
      privacy.setPrivacy(const Privacy(ghostMode: true));
      await open();
      repo.calls.clear();
      privacyRepo.afterUpdate = const Privacy(sharingEnabled: true);
      expect(await vm.leaveGhostMode(), isTrue);
      await pumpEventQueue();
      expect(privacyRepo.updates, [
        {'ghost_mode': false},
      ]);
      expect(vm.phase, NearbyPhase.ready);
      expect(repo.calls, hasLength(1));
    });

    test('leaveGhostMode keeps Ghost Mode on when the server refuses', () async {
      privacy.setPrivacy(const Privacy(ghostMode: true));
      await open();
      privacyRepo.failUpdate = OfflineException();
      expect(await vm.leaveGhostMode(), isFalse);
      expect(vm.error, isA<OfflineException>());
      expect(vm.phase, NearbyPhase.ghost);
    });
  });

  group('SearchViewModel', () {
    late FakeUserRepository users;
    setUp(() => users = FakeUserRepository());

    void withVm(void Function(FakeAsync async, SearchViewModel vm) body, {String query = ''}) {
      FakeAsync().run((async) {
        final vm = SearchViewModel(repo, users, location, query: query);
        async.flushMicrotasks();
        body(async, vm);
        vm.dispose();
      });
    }

    test('starts empty; an initial query searches at once', () {
      withVm((async, vm) {
        expect((vm.results, vm.people.length, vm.noResults), (null, 0, false));
        expect(repo.calls, isEmpty);
      });
      repo.hits = const [_hit];
      withVm(query: 'cafe', (async, vm) {
        expect(repo.calls, ['search:cafe:null']);
        expect(vm.results?.single.name, 'Cafe');
      });
    });

    test('waits 300 ms after typing and searches only the last text', () {
      withVm((async, vm) {
        vm.setQuery('ca');
        async.elapse(const Duration(milliseconds: 200));
        vm.setQuery('cafe ');
        async.elapse(const Duration(milliseconds: 299));
        expect(repo.calls, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(repo.calls, ['search:cafe:null']);
      });
    });

    test('clearing the text clears the results without calling the server', () {
      repo.hits = const [_hit];
      withVm(query: 'cafe', (async, vm) {
        repo.calls.clear();
        vm.setQuery('  ');
        async.elapse(const Duration(seconds: 1));
        expect((vm.results, vm.people.length), (null, 0));
        expect(repo.calls, isEmpty);
      });
    });

    test('the filter picks what is searched', () {
      users.found = const [_person];
      withVm(query: 'lan', (async, vm) {
        expect(users.queries, ['lan']);
        repo.calls.clear();

        vm.setFilter(SearchFilter.shops);
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls.last, 'search:lan:SHOP');
        expect(vm.people, isEmpty);

        vm.setFilter(SearchFilter.events);
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls.last, 'search:lan:EVENT');

        repo.calls.clear();
        vm.setFilter(SearchFilter.people);
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls, isEmpty, reason: 'people only: no place search');
        expect(vm.people.single.user.username, 'lan');
        expect(vm.results, isEmpty);
      });
    });

    test('people are searched in lowercase and only from 3 characters', () {
      withVm((async, vm) {
        vm.setQuery('La');
        async.elapse(const Duration(milliseconds: 300));
        expect(users.queries, isEmpty);
        vm.setQuery('LAN');
        async.elapse(const Duration(milliseconds: 300));
        expect(users.queries, ['lan']);
      });
    });

    test('a failed people search still shows the places', () {
      repo.hits = const [_hit];
      users.failWith = ApiException(429, 'RATE_LIMITED', 'Slow down');
      withVm(query: 'cafe', (async, vm) {
        expect(vm.results, hasLength(1));
        expect(vm.people, isEmpty);
        expect(vm.error, isNull);
      });
    });

    test('noResults only after a search that found nothing', () {
      withVm(query: 'zzz', (async, vm) {
        expect(vm.noResults, isTrue);
      });
    });

    test('keeps the error when the search fails, and clears it on the next success', () {
      repo.failWith = OfflineException();
      withVm(query: 'cafe', (async, vm) {
        expect(vm.error, isA<OfflineException>());
        repo.failWith = null;
        vm.setQuery('cafe2');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.error, isNull);
      });
    });

    test('a filter with an empty box lists what is nearby; clearing the filters clears the list', () {
      repo.hits = const [_hit];
      withVm((async, vm) {
        vm.toggleEventType('SPORTS');
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls, ['search::null types=SPORTS']);
        expect(vm.results, hasLength(1));

        vm.toggleEventType('STUDY');
        vm.setRadiusKm(3);
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls.last, 'search::null types=SPORTS,STUDY r=3000');

        repo.calls.clear();
        vm.clearFilters();
        async.elapse(const Duration(seconds: 1));
        expect((vm.results, vm.filtersActive), (null, false));
        expect(repo.calls, isEmpty);
      });
    });

    test('each tab sends only the filters that belong to it', () {
      withVm(query: 'cafe', (async, vm) {
        vm.toggleEventType('STUDY');
        vm.toggleDeals();
        vm.setRadiusKm(5);
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls.last, 'search:cafe:null types=STUDY deals r=5000');

        vm.setFilter(SearchFilter.shops);
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls.last, 'search:cafe:SHOP deals r=5000');

        vm.setFilter(SearchFilter.events);
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls.last, 'search:cafe:EVENT types=STUDY r=5000');

        vm.setRadiusKm(null);
        async.elapse(const Duration(milliseconds: 300));
        expect(repo.calls.last, 'search:cafe:EVENT types=STUDY');
      });
    });

    test('noResults with filters only, and results for older filters are dropped', () {
      withVm((async, vm) {
        vm.toggleDeals();
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.noResults, isTrue);

        repo.hits = const [_hit];
        final stale = vm.search();
        vm.toggleDeals(); // the user changed the filter while the request was out
        async.flushMicrotasks();
        stale.then((_) {});
        expect(vm.results, isNull, reason: 'no filters and no text: nothing listed');
      });
    });

    test('before typing, nearby places are suggested and follow the chosen tab; a failure leaves none', () {
      repo.hits = const [_hit, SearchHit(type: 'SPORTS', id: 'e1', title: 'Football', latitude: 10.8, longitude: 106.7)];
      withVm((async, vm) {
        vm.loadNearby();
        async.flushMicrotasks();
        expect(repo.calls.last, 'search::null r=5000');
        expect(vm.idle, isTrue);
        expect(vm.suggestions.length, 2);
        vm.setFilter(SearchFilter.events);
        expect(vm.suggestions.single.id, 'e1');
        vm.setFilter(SearchFilter.shops);
        expect(vm.suggestions.single.name, 'Cafe');
        vm.setQuery('x');
        expect(vm.idle, isFalse);
        repo.failWith = Exception('offline');
        vm.loadNearby();
        async.flushMicrotasks();
        expect(vm.suggestions, isEmpty);
      });
    });

    test('a quick search fills the box and searches at once', () {
      repo.hits = const [_hit];
      withVm((async, vm) {
        vm.quickSearch('cà phê');
        expect(vm.query, 'cà phê');
        expect(vm.idle, isFalse);
        async.flushMicrotasks();
        expect(repo.calls.last, 'search:cà phê:null');
        expect(vm.results, [_hit]);
      });
    });

    test('results that arrive after the user typed more are dropped', () {
      repo.hits = const [_hit];
      withVm((async, vm) {
        vm.setQuery('cafe');
        async.elapse(const Duration(milliseconds: 300));
        final late = vm.search();
        vm.query = 'cafe house';
        async.flushMicrotasks();
        late.then((_) {});
        expect(repo.calls.last, 'search:cafe:null');
        expect(vm.results?.single.name, 'Cafe', reason: 'still the earlier results');
      });
    });
  });
}
