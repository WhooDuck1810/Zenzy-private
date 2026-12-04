import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/data/realtime.dart';
import 'package:zenzy_frontend/features/friends/data/friend_repository.dart';
import 'package:zenzy_frontend/features/friends/viewmodel/friends_view_model.dart';
import 'package:zenzy_frontend/features/notifications/data/notification_repository.dart';
import 'package:zenzy_frontend/features/notifications/viewmodel/notification_settings_view_model.dart';
import 'package:zenzy_frontend/features/notifications/viewmodel/notifications_view_model.dart';
import 'package:zenzy_frontend/features/privacy/viewmodel/blocklist_view_model.dart';
import 'package:zenzy_frontend/features/profile/data/user_repository.dart';

PublicUser _user(String id) => PublicUser(id: id, username: id, displayName: id.toUpperCase());

FriendItem _friend(String id, {String status = 'ACCEPTED', String? direction, bool close = false}) =>
    FriendItem(requestId: 'r_$id', user: _user(id), status: status, direction: direction, closeFriend: close);

class _Friends implements FriendRepository {
  List<FriendItem> accepted = const [];
  List<FriendItem> pending = const [];
  List<BlockItem> blocked = const [];
  Object? failWith;
  final failOn = <String, Object>{};
  final calls = <String>[];

  Future<void> _rec(String name, [String detail = '']) async {
    calls.add(detail.isEmpty ? name : '$name:$detail');
    final e = failOn[name] ?? failWith;
    if (e != null) throw e;
  }

  @override
  Future<Fetched<Paged<FriendItem>>> friends([String status = 'ACCEPTED']) async {
    await _rec('friends', status);
    return Fetched(Paged(status == 'ACCEPTED' ? accepted : pending, null));
  }

  @override
  Future<List<BlockItem>> blocks() async {
    await _rec('blocks');
    return blocked;
  }

  @override
  Future<void> request(String userId) => _rec('request', userId);
  @override
  Future<void> respond(String requestId, bool accept) => _rec('respond', '$requestId:$accept');
  @override
  Future<void> remove(String userId) => _rec('remove', userId);
  @override
  Future<void> setClose(String userId, bool close) => _rec('setClose', '$userId:$close');
  @override
  Future<void> block(String userId) => _rec('block', userId);
  @override
  Future<void> unblock(String userId) => _rec('unblock', userId);
}

class _Users implements UserRepository {
  List<UserProfile> found = const [];
  Object? failWith;
  final queries = <String>[];

  @override
  Future<List<UserProfile>> search(String username) async {
    queries.add(username);
    final e = failWith;
    if (e != null) throw e;
    return found;
  }

  @override
  Future<UserProfile> profile(String id) => throw UnimplementedError();
}

class _Notifications implements NotificationRepository {
  @override
  Map<String, bool> knownSettings = const {};

  @override
  bool enabled(String type) => knownSettings[type] ?? true;

  @override
  Future<void> registerDevice(String token) async => _rec('registerDevice', token);

  @override
  Future<void> unregisterDevice(String token) async => _rec('unregisterDevice', token);

  NotificationPage page = const NotificationPage([], 0);
  bool offline = false;
  Map<String, bool> settingsData = const {};
  Object? failWith;
  final failOn = <String, Object>{};
  final calls = <String>[];

  void _rec(String name, [String detail = '']) {
    calls.add(detail.isEmpty ? name : '$name:$detail');
    final e = failOn[name] ?? failWith;
    if (e != null) throw e;
  }

  @override
  Future<Fetched<NotificationPage>> list() async {
    _rec('list');
    return Fetched(page, offline: offline);
  }

  @override
  Future<void> readAll() async => _rec('readAll');

  @override
  Future<void> read(String id) async => _rec('read', id);

  @override
  Future<Map<String, bool>> settings() async {
    _rec('settings');
    return settingsData;
  }

  @override
  Future<Map<String, bool>> setSetting(String type, bool on) async {
    _rec('setSetting', '$type:$on');
    return {...settingsData, type: on};
  }
}

AppNotification _notif(String id, {String type = 'CHAT_MESSAGE', Map<String, dynamic> payload = const {}, bool read = false}) =>
    AppNotification(id: id, type: type, payload: payload, readAt: read ? 'x' : null, createdAt: 'now');

void main() {
  group('FriendsViewModel (UC-05)', () {
    late _Friends repo;
    late _Users users;

    setUp(() {
      repo = _Friends();
      users = _Users();
    });

    void withVm(void Function(FakeAsync async, FriendsViewModel vm) body, {FriendsTab tab = FriendsTab.friends}) {
      FakeAsync().run((async) {
        final vm = FriendsViewModel(repo, users, tab: tab);
        async.flushMicrotasks();
        body(async, vm);
        vm.dispose();
      });
    }

    test('loads friends and pending requests, and counts incoming ones', () {
      repo
        ..accepted = [_friend('a'), _friend('b', close: true)]
        ..pending = [_friend('c', status: 'PENDING', direction: 'INCOMING'), _friend('d', status: 'PENDING', direction: 'OUTGOING')];
      withVm((async, vm) {
        expect(repo.calls, containsAll(['friends:ACCEPTED', 'friends:PENDING']));
        expect(vm.friends.map((f) => f.user.id), ['a', 'b']);
        expect(vm.pending, hasLength(2));
        expect(vm.incomingCount, 1);
        expect(vm.friendsState, isA<Ready<Paged<FriendItem>>>());
      });
    });

    test('opens on the requested tab; picking the same tab does nothing', () {
      withVm(tab: FriendsTab.find, (async, vm) {
        expect(vm.tab, FriendsTab.find);
        var count = 0;
        vm.addListener(() => count++);
        vm.selectTab(FriendsTab.find);
        expect(count, 0);
        vm.selectTab(FriendsTab.requests);
        expect(count, 1);
      });
    });

    test('each list shows its error and can be reloaded alone', () {
      repo.failWith = OfflineException();
      withVm((async, vm) {
        expect(vm.friendsState, isA<Failed<Paged<FriendItem>>>());
        expect(vm.pendingState, isA<Failed<Paged<FriendItem>>>());
        repo.failWith = null;
        vm.reloadFriends();
        async.flushMicrotasks();
        expect(vm.friendsState, isA<Ready<Paged<FriendItem>>>());
        expect(vm.pendingState, isA<Failed<Paged<FriendItem>>>());
        vm.reloadPending();
        async.flushMicrotasks();
        expect(vm.pendingState, isA<Ready<Paged<FriendItem>>>());
      });
    });

    test('search waits 300 ms, needs 3 characters and uses lowercase (anti-scraping)', () {
      users.found = [UserProfile(user: _user('lan'))];
      withVm(tab: FriendsTab.find, (async, vm) {
        vm.setQuery('La');
        expect((vm.queryTooShort, vm.noResults), (true, false));
        async.elapse(const Duration(seconds: 1));
        expect(users.queries, isEmpty);

        vm.setQuery('LAN');
        async.elapse(const Duration(milliseconds: 299));
        expect(users.queries, isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(users.queries, ['lan']);
        expect(vm.results.single.user.id, 'lan');
        expect((vm.queryTooShort, vm.noResults), (false, false));
      });
    });

    test('typing again before the wait ends searches only the last text; clearing empties the results', () {
      users.found = [UserProfile(user: _user('lan'))];
      withVm(tab: FriendsTab.find, (async, vm) {
        vm.setQuery('lan');
        async.elapse(const Duration(milliseconds: 100));
        vm.setQuery('lanx');
        async.elapse(const Duration(milliseconds: 300));
        expect(users.queries, ['lanx']);
        vm.setQuery('');
        expect(vm.results, isEmpty);
        async.elapse(const Duration(seconds: 1));
        expect(users.queries, ['lanx']);
      });
    });

    test('no results is only reported after a search of at least 3 characters', () {
      withVm(tab: FriendsTab.find, (async, vm) {
        expect(vm.noResults, isFalse);
        vm.setQuery('zzz');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.noResults, isTrue);
      });
    });

    test('a rate-limited search is reported once; other search errors look like no results', () {
      withVm(tab: FriendsTab.find, (async, vm) {
        users.failWith = ApiException(429, 'RATE_LIMITED', 'Slow down');
        vm.setQuery('lan');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.takeSearchError(), isA<ApiException>());
        expect(vm.takeSearchError(), isNull);

        users.failWith = OfflineException();
        vm.setQuery('lanx');
        async.elapse(const Duration(milliseconds: 300));
        expect(vm.takeSearchError(), isNull);
        expect(vm.results, isEmpty);
      });
    });

    test('actions call the repository, then reload both lists', () {
      withVm((async, vm) {
        final incoming = _friend('c', status: 'PENDING', direction: 'INCOMING');
        final outgoing = _friend('d', status: 'PENDING', direction: 'OUTGOING');
        final results = <bool>[];
        vm.sendRequest('x').then(results.add);
        vm.accept(incoming).then(results.add);
        vm.decline(incoming).then(results.add);
        vm.cancelRequest(outgoing).then(results.add);
        vm.toggleCloseFriend(_friend('a')).then(results.add);
        vm.toggleCloseFriend(_friend('b', close: true)).then(results.add);
        async.flushMicrotasks();
        expect(results, everyElement(isTrue));
        expect(repo.calls.where((c) => !c.startsWith('friends')),
            ['request:x', 'respond:r_c:true', 'respond:r_c:false', 'remove:d', 'setClose:a:true', 'setClose:b:false']);
        expect(repo.calls.where((c) => c.startsWith('friends')).length, greaterThan(2));
      });
    });

    test('a refused action keeps the error', () {
      withVm((async, vm) {
        repo.failOn['request'] = ApiException(409, 'ALREADY_PENDING', 'Pending');
        bool? ok;
        vm.sendRequest('x').then((v) => ok = v);
        async.flushMicrotasks();
        expect(ok, isFalse);
        expect((vm.error as ApiException).code, 'ALREADY_PENDING');
      });
    });
  });

  group('BlocklistViewModel', () {
    late _Friends repo;
    late BlocklistViewModel vm;
    setUp(() => repo = _Friends());
    tearDown(() => vm.dispose());

    test('loads the blocked users', () async {
      repo.blocked = [BlockItem(_user('a'))];
      vm = BlocklistViewModel(repo);
      expect(vm.state, isA<Loading<List<BlockItem>>>());
      await pumpEventQueue();
      expect((vm.state as Ready<List<BlockItem>>).value.single.user.id, 'a');
    });

    test('shows the error, then recovers on reload', () async {
      repo.failWith = OfflineException();
      vm = BlocklistViewModel(repo);
      await pumpEventQueue();
      expect(vm.state, isA<Failed<List<BlockItem>>>());
      repo.failWith = null;
      await vm.reload();
      expect(vm.state, isA<Ready<List<BlockItem>>>());
    });

    test('unblock removes the person and reloads the list', () async {
      repo.blocked = [BlockItem(_user('a'))];
      vm = BlocklistViewModel(repo);
      await pumpEventQueue();
      repo.blocked = const [];
      expect(await vm.unblock('a'), isTrue);
      await pumpEventQueue();
      expect(repo.calls, contains('unblock:a'));
      expect((vm.state as Ready<List<BlockItem>>).value, isEmpty);
    });

    test('a refused unblock keeps the error', () async {
      vm = BlocklistViewModel(repo);
      await pumpEventQueue();
      repo.failOn['unblock'] = OfflineException();
      expect(await vm.unblock('a'), isFalse);
      expect(vm.error, isA<OfflineException>());
    });
  });

  group('NotificationsViewModel (UC-22)', () {
    late _Notifications repo;
    late StreamController<RtEvent> realtime;
    late int allRead;
    late NotificationsViewModel vm;

    setUp(() {
      repo = _Notifications();
      realtime = StreamController<RtEvent>.broadcast(sync: true);
      allRead = 0;
    });
    tearDown(() async {
      vm.dispose();
      await realtime.close();
    });

    Future<void> open() async {
      vm = NotificationsViewModel(repo, realtime.stream, onAllRead: () => allRead++);
      await pumpEventQueue();
    }

    test('loads the list; cached data is offline', () async {
      repo
        ..page = NotificationPage([_notif('n1'), _notif('n2', read: true)], 1)
        ..offline = true;
      vm = NotificationsViewModel(repo, realtime.stream, onAllRead: () {});
      expect(vm.state, isA<Loading<NotificationPage>>());
      expect(vm.items, isEmpty);
      await pumpEventQueue();
      expect(vm.items.map((n) => n.id), ['n1', 'n2']);
      expect(vm.offline, isTrue);
    });

    test('a new notification reloads the list; other events do not', () async {
      await open();
      repo.calls.clear();
      realtime.add(const EventChanged('e1', null));
      await pumpEventQueue();
      expect(repo.calls, isEmpty);
      realtime.add(NewNotification(_notif('n9')));
      await pumpEventQueue();
      expect(repo.calls, ['list']);
    });

    test('shows the error, then recovers on reload and refresh', () async {
      repo.failWith = OfflineException();
      await open();
      expect(vm.state, isA<Failed<NotificationPage>>());
      repo.failWith = null;
      await vm.reload();
      expect(vm.state, isA<Ready<NotificationPage>>());
      await vm.refresh();
    });

    test('open marks it read and says where to go', () async {
      repo.page = NotificationPage([_notif('n1', type: 'EVENT_UPDATE', payload: {'event_id': 'e1', 'ignored': 'x'})], 1);
      await open();
      final data = vm.open(vm.items.single);
      expect(data, {'type': 'EVENT_UPDATE', 'event_id': 'e1'});
      expect(vm.items.single.readAt, isNotNull);
      await pumpEventQueue();
      expect(repo.calls, contains('read:n1'));
    });

    test('a join request opens the event, not the profile of the person asking', () async {
      repo.page = NotificationPage([
        _notif('n1', type: 'EVENT_JOIN_REQUEST', payload: {'event_id': 'e1', 'user_id': 'u2'})
      ], 1);
      await open();
      expect(vm.open(vm.items.single), {'type': 'EVENT_JOIN_REQUEST', 'event_id': 'e1'});
      repo.page = NotificationPage([
        _notif('n2', type: 'FRIEND_REQUEST', payload: {'user_id': 'u2', 'conversation_id': 'c1', 'shop_id': 's1'})
      ], 1);
      await vm.reload();
      expect(vm.open(vm.items.single), {'type': 'FRIEND_REQUEST', 'conversation_id': 'c1', 'user_id': 'u2', 'shop_id': 's1'});
    });

    test('a failed mark-as-read on the server is ignored', () async {
      repo.page = NotificationPage([_notif('n1')], 1);
      await open();
      repo.failOn['read'] = OfflineException();
      vm.open(vm.items.single);
      await pumpEventQueue();
      expect(vm.items.single.readAt, isNotNull);
    });

    test('mark all read tells the app and reloads', () async {
      await open();
      repo.calls.clear();
      expect(await vm.markAllRead(), isTrue);
      await pumpEventQueue();
      expect(allRead, 1);
      expect(repo.calls, ['readAll', 'list']);
    });

    test('a failed mark all read changes nothing', () async {
      await open();
      repo.failOn['readAll'] = OfflineException();
      expect(await vm.markAllRead(), isFalse);
      expect(allRead, 0);
    });
  });

  group('NotificationSettingsViewModel', () {
    late _Notifications repo;
    late NotificationSettingsViewModel vm;
    setUp(() => repo = _Notifications());
    tearDown(() => vm.dispose());

    test('lists nine types; a type without a saved setting counts as on', () async {
      expect(notificationTypes, hasLength(9));
      repo.settingsData = {'CHAT_MESSAGE': false};
      vm = NotificationSettingsViewModel(repo);
      expect(vm.state, isA<Loading<Map<String, bool>>>());
      await pumpEventQueue();
      expect(vm.isOn('CHAT_MESSAGE'), isFalse);
      expect(vm.isOn('FRIEND_REQUEST'), isTrue);
    });

    test('shows the error, then recovers on reload', () async {
      repo.failWith = OfflineException();
      vm = NotificationSettingsViewModel(repo);
      await pumpEventQueue();
      expect(vm.state, isA<Failed<Map<String, bool>>>());
      repo.failWith = null;
      await vm.reload();
      expect(vm.state, isA<Ready<Map<String, bool>>>());
    });

    test('a change shows at once and is saved on the server', () async {
      vm = NotificationSettingsViewModel(repo);
      await pumpEventQueue();
      final saving = vm.setOn('CHAT_MESSAGE', false);
      expect(vm.isOn('CHAT_MESSAGE'), isFalse, reason: 'before the server answers');
      expect(await saving, isTrue);
      expect(repo.calls, contains('setSetting:CHAT_MESSAGE:false'));
    });

    test('a refused change is undone by reloading the real settings', () async {
      repo.settingsData = {'CHAT_MESSAGE': true};
      vm = NotificationSettingsViewModel(repo);
      await pumpEventQueue();
      repo.failOn['setSetting'] = OfflineException();
      expect(await vm.setOn('CHAT_MESSAGE', false), isFalse);
      expect(vm.error, isA<OfflineException>());
      await pumpEventQueue();
      expect(vm.isOn('CHAT_MESSAGE'), isTrue);
    });
  });
}
