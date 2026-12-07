import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/data/realtime.dart';
import 'package:zenzy_frontend/features/map/data/map_filters.dart';
import 'package:zenzy_frontend/features/map/viewmodel/map_view_model.dart';
import 'package:zenzy_frontend/models/lat_lon.dart';

import '../fakes.dart';

void main() {
  late FakeMapRepository repo;
  late FakeLocationService location;
  late FakePrivacyStore privacy;
  late StreamController<RtEvent> realtime;
  late ValueNotifier<bool> connected;

  setUp(() {
    repo = FakeMapRepository();
    location = FakeLocationService();
    privacy = FakePrivacyStore();
    realtime = StreamController<RtEvent>.broadcast(sync: true);
    connected = ValueNotifier(true);
  });

  /// Chạy [body] với thời gian giả; ViewModel đã tải xong lần đầu.
  void withVm(void Function(FakeAsync async, MapViewModel vm) body, {bool loaded = true}) {
    FakeAsync().run((async) {
      final vm = MapViewModel(repo, location, privacy, realtime: realtime.stream, socketConnected: connected);
      if (loaded) async.elapse(const Duration(milliseconds: 250));
      body(async, vm);
      vm.dispose();
      async.flushMicrotasks();
    });
  }

  group('loading', () {
    test('waits for the map to settle, then loads around the device (SEQ-01)', () {
      withVm(loaded: false, (async, vm) {
        expect(vm.loading, isTrue);
        async.elapse(const Duration(milliseconds: 249));
        expect(repo.calls, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(repo.calls, ['nearby:10.8,106.7:null']);
        expect(vm.state, isA<Ready<Nearby>>());
        expect(vm.center, here);
      });
    });

    test('moving the map again before it settles loads only the last position', () {
      withVm(loaded: false, (async, vm) {
        vm.load(const LatLon(1, 1));
        async.elapse(const Duration(milliseconds: 100));
        vm.load(const LatLon(2, 2));
        async.elapse(const Duration(milliseconds: 250));
        expect(repo.calls, ['nearby:2.0,2.0:null']);
        expect(vm.center, const LatLon(2, 2));
      });
    });

    test('shows the error when the first load fails', () {
      repo.failWith = OfflineException();
      withVm((async, vm) {
        expect(vm.loadError, isA<OfflineException>());
        expect(vm.data, isNull);
        expect(offlineStatus.value, isTrue);
      });
    });

    test('keeps the markers when a later load fails', () {
      repo.nearbyData = Nearby(friends: [aFriend('a')]);
      withVm((async, vm) {
        repo.failWith = OfflineException();
        vm.load(here);
        async.elapse(const Duration(milliseconds: 250));
        expect(vm.data?.friends, hasLength(1));
        expect(vm.loadError, isNull);
      });
    });

    test('marks cached data as offline (NFR-05)', () {
      repo.nearbyOffline = true;
      withVm((async, vm) {
        expect(vm.offline, isTrue);
      });
    });

    test('retry loads around the device again', () {
      withVm((async, vm) {
        vm.load(const LatLon(1, 1));
        async.elapse(const Duration(milliseconds: 250));
        repo.calls.clear();
        vm.retry();
        async.elapse(const Duration(milliseconds: 250));
        expect(repo.calls, ['nearby:10.8,106.7:null']);
      });
    });

    test('reloads every 30 s only while the socket is down (spec 4.2)', () {
      withVm((async, vm) {
        repo.calls.clear();
        async.elapse(const Duration(seconds: 30));
        expect(repo.calls, isEmpty);
        connected.value = false;
        async.elapse(const Duration(seconds: 30));
        expect(repo.calls, hasLength(1));
      });
    });
  });

  group('crowded map', () {
    late ValueNotifier<Me?> me;
    late _MemoryCrowdHint hint;
    Shop shop(int i, String tag) => Shop(id: '$i', name: 'S$i', latitude: 10.8, longitude: 106.7, tags: [tag]);
    Me user(List<String> interests) => Me(id: 'u', username: 'u', displayName: 'U', interests: interests);

    setUp(() {
      me = ValueNotifier(user(['coffee']));
      hint = _MemoryCrowdHint();
      location.permission = true;
      repo.nearbyData = Nearby(shops: [for (var i = 0; i < 20; i++) shop(i, i < 5 ? 'coffee' : 'bakery')]);
    });

    void withCrowd(void Function(FakeAsync async, MapViewModel vm) body) => FakeAsync().run((async) {
          final vm = MapViewModel(repo, location, privacy,
              realtime: realtime.stream, socketConnected: connected, me: me, crowdHint: hint);
          async.elapse(const Duration(milliseconds: 250));
          body(async, vm);
          vm.dispose();
          async.flushMicrotasks();
        });

    test('from 20 places on, offers the interest filter; accepting turns it on and does not ask again', () {
      withCrowd((async, vm) {
        expect((vm.hint, vm.placesCount, vm.hasInterests), (MapHint.crowded, 20, true));
        vm.acceptCrowdHint();
        async.elapse(const Duration(milliseconds: 10));
        expect(repo.calls.last, endsWith('personalized'));
        expect(vm.hint, isNot(MapHint.crowded));
        vm.togglePersonalized();
        expect(vm.hint, isNot(MapHint.crowded));
      });
    });

    test('"Not now" hides it for a week, also after a restart', () {
      withCrowd((async, vm) {
        vm.snoozeCrowdHint();
        expect(vm.hint, isNot(MapHint.crowded));
        expect(vm.filters.personalized, isFalse);
      });
      expect(hint.until!.difference(DateTime.now()).inDays, inInclusiveRange(6, 7));
      withCrowd((async, vm) => expect(vm.hint, isNot(MapHint.crowded)));
      hint.until = DateTime.now().subtract(const Duration(minutes: 1));
      withCrowd((async, vm) => expect(vm.hint, MapHint.crowded));
    });

    test('without interests it invites to choose some, then offers the filter', () {
      me.value = user([]);
      withCrowd((async, vm) {
        expect((vm.hint, vm.hasInterests), (MapHint.crowded, false));
        me.value = user(['coffee']);
        expect((vm.hint, vm.hasInterests), (MapHint.crowded, true));
      });
    });

    test('stays away when the filter would leave nothing or everything, and below 20 places', () {
      me.value = user(['music']);
      withCrowd((async, vm) => expect(vm.hint, isNot(MapHint.crowded)));
      me.value = user(['coffee', 'bakery']);
      withCrowd((async, vm) => expect(vm.hint, isNot(MapHint.crowded)));
      me.value = user(['coffee']);
      repo.nearbyData = Nearby(shops: repo.nearbyData.shops.take(19).toList());
      withCrowd((async, vm) => expect(vm.hint, isNot(MapHint.crowded)));
    });

    test('the question about location comes first', () {
      location.permission = false;
      withCrowd((async, vm) => expect(vm.hint, MapHint.allowLocation));
    });
  });

  group('realtime', () {
    test('a friend who moves is updated in place', () {
      repo.nearbyData = Nearby(friends: [aFriend('a'), aFriend('b')]);
      withVm((async, vm) {
        repo.calls.clear();
        realtime.add(const LocationUpdate('a', 11.0, 107.0, 'later'));
        final a = vm.data!.friends.first;
        expect((a.latitude, a.longitude, a.updatedAt), (11.0, 107.0, 'later'));
        expect(vm.data!.friends.last.latitude, 10.8);
        expect(repo.calls, isEmpty);
      });
    });

    test('a friend who appears triggers a reload to get the profile', () {
      withVm((async, vm) {
        repo.calls.clear();
        realtime.add(const LocationUpdate('new', 11.0, 107.0, 'later'));
        async.elapse(Duration.zero);
        expect(repo.calls, hasLength(1));
      });
    });

    test('a friend who turns on Ghost Mode disappears at once (NFR-04)', () {
      repo.nearbyData = Nearby(friends: [aFriend('a'), aFriend('b')]);
      withVm((async, vm) {
        realtime.add(const LocationHide('a'));
        expect(vm.data!.friends.map((f) => f.user.id), ['b']);
      });
    });

    test('an event change reloads; other events and early events are ignored', () {
      withVm((async, vm) {
        repo.calls.clear();
        realtime.add(const NewNotification(AppNotification(id: 'n', type: 't', payload: {}, createdAt: 'x')));
        async.elapse(Duration.zero);
        expect(repo.calls, isEmpty);
        realtime.add(const EventChanged('e1', 'OPEN'));
        async.elapse(Duration.zero);
        expect(repo.calls, hasLength(1));
      });
      repo.calls.clear();
      withVm(loaded: false, (async, vm) {
        realtime.add(const LocationHide('a'));
        expect(vm.data, isNull);
      });
    });
  });

  group('markers', () {
    test('the chips show and hide each kind of marker', () {
      repo.nearbyData = Nearby(friends: [aFriend('a')], events: [aMapEvent('e')], shops: [aShop('s')]);
      withVm((async, vm) {
        expect((vm.visibleFriends.length, vm.visibleEvents.length, vm.visibleShops.length), (1, 1, 1));
        vm
          ..toggleFriends()
          ..toggleEvents()
          ..toggleShops();
        expect((vm.visibleFriends.length, vm.visibleEvents.length, vm.visibleShops.length), (0, 0, 0));
        expect((vm.showFriends, vm.showEvents, vm.showShops), (false, false, false));
      });
    });

    test('select and clearSelection', () {
      withVm((async, vm) {
        var count = 0;
        vm.addListener(() => count++);
        vm.select(ShopSelection(aShop('s')));
        expect(vm.selected, isA<ShopSelection>());
        vm.select(EventSelection(aMapEvent('e')));
        expect((vm.selected as EventSelection).event.id, 'e');
        vm.clearSelection();
        expect(vm.selected, isNull);
        expect(count, 3);
      });
    });

    test('a selected friend keeps following their latest position', () {
      final a = aFriend('a');
      repo.nearbyData = Nearby(friends: [a]);
      withVm((async, vm) {
        vm.select(FriendSelection(a));
        realtime.add(const LocationUpdate('a', 11.0, 107.0, 'later'));
        expect(vm.currentOf(a).latitude, 11.0);
        expect(vm.currentOf(aFriend('gone')).user.id, 'gone');
      });
    });

    test('nearestLiveEvent picks the closest live pin', () {
      repo.nearbyData = Nearby(events: [aMapEvent('far', live: true, lat: 10.9), aMapEvent('near', live: true, lat: 10.801), aMapEvent('later')]);
      withVm((async, vm) {
        expect(vm.nearestLiveEvent?.id, 'near');
        expect(vm.distanceTo(10.8, 106.7), 0);
        expect(vm.distanceTo(10.801, 106.7), closeTo(111, 2));
      });
    });
  });

  group('filters', () {
    Event typed(String id, String type) =>
        Event(id: id, hostId: 'h', title: id, type: type, latitude: 10.8, longitude: 106.7, startTime: 'a', endTime: 'b');
    Shop withDeal(String id) => Shop.fromJson({'id': id, 'name': id, 'latitude': 10.8, 'longitude': 106.7, 'has_active_deal': true});

    test('event types and "with a deal" filter the markers on the device, without a new request', () {
      repo.nearbyData = Nearby(events: [typed('s', 'SPORTS'), typed('t', 'STUDY'), typed('o', 'OTHER')], shops: [aShop('plain'), withDeal('deal')]);
      withVm((async, vm) {
        vm.toggleEventType('SPORTS');
        vm.toggleEventType('STUDY');
        expect(vm.visibleEvents.map((e) => e.id), ['s', 't']);
        vm.toggleDealsOnly();
        expect(vm.visibleShops.map((s) => s.id), ['deal']);
        expect(vm.filters.activeCount, 2);
        async.elapse(const Duration(seconds: 1));
        expect(repo.calls, hasLength(1));
        // Picking every type is the same as no type filter.
        vm
          ..toggleEventType('EVENT')
          ..toggleEventType('OTHER');
        expect(vm.filters.eventTypes, isEmpty);
      });
    });

    test('distance and "match my interests" load again from the server', () {
      withVm((async, vm) {
        vm.setRadiusKm(2);
        async.elapse(const Duration(milliseconds: 10));
        vm.togglePersonalized();
        async.elapse(const Duration(milliseconds: 10));
        expect(repo.calls.skip(1), ['nearby:10.8,106.7:null r=2000', 'nearby:10.8,106.7:null r=2000 personalized']);
        vm.setRadiusKm(50);
        expect(vm.filters.radiusKm, MapFilters.maxRadiusKm);
      });
    });

    test('reports how many places the interest filter left out', () {
      repo.nearbyData = const Nearby(personalized: true, hiddenCount: 4);
      withVm((async, vm) => expect(vm.hiddenByInterests, 4));
    });

    test('hiding a kind of marker closes its open card', () {
      repo.nearbyData = Nearby(shops: [aShop('s')]);
      withVm((async, vm) {
        vm.select(ShopSelection(aShop('s')));
        vm.toggleShops();
        expect(vm.selected, isNull);
      });
    });

    test('are saved and restored on the next start; reset goes back to the defaults', () {
      final storage = _MemoryFilters(const MapFilters(radiusKm: 3, dealsOnly: true));
      FakeAsync().run((async) {
        final vm = MapViewModel(repo, location, privacy, realtime: realtime.stream, socketConnected: connected, filterStorage: storage);
        async.elapse(const Duration(milliseconds: 250));
        expect((vm.filters.radiusKm, vm.filters.dealsOnly), (3, true));
        expect(repo.calls.last, 'nearby:10.8,106.7:null r=3000');
        vm.toggleFriends();
        expect(storage.saved!.friends, isFalse);
        vm.resetFilters();
        expect(storage.saved!.isDefault, isTrue);
        vm.dispose();
        async.flushMicrotasks();
      });
    });

    test('Ghost Mode can be switched from the filter sheet', () {
      final privacyRepo = FakePrivacyRepository()..afterUpdate = const Privacy(ghostMode: true);
      FakeAsync().run((async) {
        final vm = MapViewModel(repo, location, privacy, realtime: realtime.stream, socketConnected: connected, privacyRepo: privacyRepo);
        bool? ok;
        vm.setGhostMode(true).then((v) => ok = v);
        async.flushMicrotasks();
        expect(ok, isTrue);
        expect(privacyRepo.updates, [
          {'ghost_mode': true}
        ]);
        expect(vm.privacy.ghostMode, isTrue);
        vm.dispose();
        async.flushMicrotasks();
      });
    });

    test('MapFilters survive a JSON round trip and ignore unknown values', () {
      const f = MapFilters(friends: false, eventTypes: {'STUDY'}, radiusKm: 7, personalized: true);
      final back = MapFilters.fromJson(f.toJson());
      expect((back.friends, back.radiusKm, back.personalized), (false, 7, true));
      expect(back.eventTypes, {'STUDY'});
      final odd = MapFilters.fromJson({'event_types': ['PARTY', 'SPORTS'], 'radius_km': 99, 'friends': 'yes'});
      expect((odd.radiusKm, odd.friends), (10, true));
      expect(odd.eventTypes, {'SPORTS'});
    });
  });

  group('hint card', () {
    MapHint hintWith({Nearby data = const Nearby(), void Function(MapViewModel vm)? prepare}) {
      repo.nearbyData = data;
      late MapHint h;
      withVm((async, vm) {
        prepare?.call(vm);
        async.flushMicrotasks();
        h = vm.hint;
      });
      return h;
    }

    test('asks for location permission first', () {
      location.permission = false;
      expect(hintWith(), MapHint.allowLocation);
    });

    test('says location is off after the user refuses', () {
      location
        ..permission = false
        ..grantOnRequest = false;
      expect(hintWith(prepare: (vm) => vm.askLocation()), MapHint.locationDenied);
    });

    test('then GPS, then sharing', () {
      location.gps = false;
      expect(hintWith(), MapHint.gpsOff);
      location.gps = true;
      privacy.setPrivacy(const Privacy());
      expect(hintWith(), MapHint.notSharing);
      privacy.setPrivacy(const Privacy(ghostMode: true));
      expect(hintWith(), MapHint.noFriends, reason: 'Ghost Mode is a choice, not a prompt to share');
    });

    test('no friends, a live event, or nothing', () {
      expect(hintWith(), MapHint.noFriends);
      expect(hintWith(prepare: (vm) => vm.toggleFriends()), MapHint.none);
      expect(hintWith(data: Nearby(events: [aMapEvent('e', live: true)])), MapHint.liveEvent);
      expect(hintWith(data: Nearby(friends: [aFriend('a')])), MapHint.none);
    });

    test('offers a retry when nothing could be loaded', () {
      repo.failWith = OfflineException();
      expect(hintWith(), MapHint.loadFailed);
    });

    test('nothing while the first load is running', () {
      withVm(loaded: false, (async, vm) {
        async.flushMicrotasks();
        expect(vm.hint, MapHint.none);
      });
    });
  });

  group('location permission', () {
    test('starts reading the position when permission is already granted', () {
      withVm((async, vm) {
        expect(vm.hasPermission, isTrue);
        expect(vm.gpsOn, isTrue);
        expect(location.started, 1);
      });
    });

    test('askLocation grants and clears the denied flag', () {
      location.permission = false;
      withVm((async, vm) {
        expect(vm.hasPermission, isFalse);
        expect(location.started, 0);
        bool? ok;
        vm.askLocation().then((v) => ok = v);
        async.flushMicrotasks();
        expect((ok, vm.hasPermission, vm.permissionDenied), (true, true, false));
      });
    });

    test('redraws when the privacy settings change', () {
      withVm((async, vm) {
        var count = 0;
        vm.addListener(() => count++);
        privacy.setPrivacy(const Privacy(ghostMode: true));
        expect(count, 1);
        expect(vm.privacy.ghostMode, isTrue);
      });
    });
  });

  test('dispose stops the timers and the socket subscription', () {
    FakeAsync().run((async) {
      final vm = MapViewModel(repo, location, privacy, realtime: realtime.stream, socketConnected: connected);
      final pending = vm.askLocation();
      vm.dispose();
      async.elapse(const Duration(minutes: 1));
      pending.then((_) {});
      async.flushMicrotasks();
      expect(repo.calls, isEmpty);
      expect(async.pendingTimers, isEmpty);
      expect(realtime.hasListener, isFalse);
    });
  });
}

class _MemoryCrowdHint implements CrowdHintStorage {
  DateTime? until;
  @override
  Future<DateTime?> snoozedUntil() async => until;
  @override
  Future<void> snooze(DateTime u) async => until = u;
}

class _MemoryFilters implements MapFilterStorage {
  _MemoryFilters([this.saved]);
  MapFilters? saved;
  @override
  Future<MapFilters?> load() async => saved;
  @override
  Future<void> save(MapFilters f) async => saved = f;
}
