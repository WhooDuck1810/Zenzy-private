import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/chat/data/chat_repository.dart';
import 'package:zenzy_frontend/features/feed/data/post_repository.dart';
import 'package:zenzy_frontend/features/friends/data/friend_repository.dart';
import 'package:zenzy_frontend/features/profile/data/account_session.dart';
import 'package:zenzy_frontend/features/profile/data/user_repository.dart';
import 'package:zenzy_frontend/features/profile/viewmodel/account_view_models.dart';
import 'package:zenzy_frontend/features/profile/viewmodel/profile_view_model.dart';

import '../auth/fakes.dart' show FakeAuthRepository;
import '../chat/fakes.dart' show aConversation;

const _me = Me(id: 'u1', username: 'minh', displayName: 'Minh', bio: 'hi', email: 'minh@example.com');

Post _post(String id) => Post(id: id, text: 'post $id', createdAt: 'x');

class FakeAccountSession implements AccountSession {
  FakeAccountSession([Me? me]) : me = ValueNotifier(me);

  @override
  final ValueNotifier<Me?> me;
  int refreshed = 0;
  int loggedOut = 0;
  int ended = 0;

  /// Hồ sơ mà lần `refreshMe` kế tiếp nạp vào.
  Me? loaded;

  @override
  void setMe(Me profile) => me.value = profile;

  @override
  Future<void> refreshMe() async {
    refreshed++;
    if (loaded != null) me.value = loaded;
  }

  @override
  Future<void> logout() async => loggedOut++;

  @override
  Future<void> endSession() async => ended++;
}

class _Posts implements PostRepository {
  List<Post> mine = const [];
  List<Post> saved_ = const [];
  Object? failWith;
  final calls = <String>[];

  @override
  Future<List<Post>> byAuthor(String userId) async {
    calls.add('byAuthor:$userId');
    final e = failWith;
    if (e != null) throw e;
    return mine;
  }

  @override
  Future<List<Post>> saved() async {
    calls.add('saved');
    final e = failWith;
    if (e != null) throw e;
    return saved_;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Users implements UserRepository {
  UserProfile profileData = const UserProfile(user: PublicUser(id: 'u2', username: 'lan', displayName: 'Lan'));
  Object? failWith;

  @override
  Future<UserProfile> profile(String id) async {
    final e = failWith;
    if (e != null) throw e;
    return profileData;
  }

  @override
  Future<List<UserProfile>> search(String username) => throw UnimplementedError();
}

class _Friends implements FriendRepository {
  final calls = <String>[];
  Object? failWith;

  Future<void> _rec(String c) async {
    calls.add(c);
    final e = failWith;
    if (e != null) throw e;
  }

  @override
  Future<void> request(String userId) => _rec('request:$userId');
  @override
  Future<void> respond(String requestId, bool accept) => _rec('respond:$requestId:$accept');
  @override
  Future<void> remove(String userId) => _rec('remove:$userId');
  @override
  Future<void> setClose(String userId, bool close) => _rec('setClose:$userId:$close');
  @override
  Future<void> block(String userId) => _rec('block:$userId');
  @override
  Future<void> unblock(String userId) => _rec('unblock:$userId');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Chat implements ChatRepository {
  Object? failWith;
  @override
  Future<Conversation> openDirect(String userId) async {
    final e = failWith;
    if (e != null) throw e;
    return aConversation('direct_$userId');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late FakeAccountSession session;
  late FakeAuthRepository auth;

  setUp(() {
    session = FakeAccountSession(_me);
    auth = FakeAuthRepository();
  });

  group('ProfileViewModel (own profile)', () {
    late _Posts posts;
    late ProfileViewModel vm;
    setUp(() => posts = _Posts()..mine = [_post('a'), _post('b')]);
    tearDown(() => vm.dispose());

    test('refreshes the profile, then loads my posts', () async {
      vm = ProfileViewModel(session, posts);
      await pumpEventQueue();
      expect(session.refreshed, 1);
      expect(vm.me?.username, 'minh');
      expect(vm.posts?.map((p) => p.id), ['a', 'b']);
      expect(posts.calls, ['byAuthor:u1']);
    });

    test('the next event is the soonest one that is still on and that I am in', () {
      vm = ProfileViewModel(session, posts);
      Event e(String id, int from, {String status = 'OPEN', String? my}) => Event(
          id: id, hostId: 'h', title: id, type: 'EVENT', latitude: 0, longitude: 0, status: status, myStatus: my,
          startTime: DateTime.utc(2026, 1, from).toIso8601String(), endTime: DateTime.utc(2026, 1, from, 5).toIso8601String());
      final now = DateTime.utc(2026, 1, 10);
      final mine = MyEvents([e('over', 2), e('late', 20)], [e('cancelled', 11, status: 'CANCELLED'), e('asked', 12, my: 'PENDING'), e('next', 13, my: 'APPROVED')]);
      expect(ProfileViewModel.soonestEvent(mine, now)?.id, 'next');
      expect(ProfileViewModel.soonestEvent(const MyEvents([], []), now), isNull);
    });

    test('the Saved tab loads saved posts; picking the same tab does nothing', () async {
      posts.saved_ = [_post('s')];
      vm = ProfileViewModel(session, posts);
      await pumpEventQueue();
      posts.calls.clear();
      vm.selectTab(ProfileTab.posts);
      expect(posts.calls, isEmpty);
      vm.selectTab(ProfileTab.saved);
      await pumpEventQueue();
      expect(vm.posts?.map((p) => p.id), ['s']);
    });

    test('a failed load shows an empty grid', () async {
      posts.failWith = OfflineException();
      vm = ProfileViewModel(session, posts);
      await pumpEventQueue();
      expect(vm.posts, isEmpty);
    });

    test('waits for the profile when it is not loaded yet', () async {
      session = FakeAccountSession()..loaded = _me;
      vm = ProfileViewModel(session, posts);
      await pumpEventQueue();
      expect(vm.me?.id, 'u1');
      expect(vm.posts, hasLength(2));
    });

    test('stops when there is still no profile', () async {
      session = FakeAccountSession();
      vm = ProfileViewModel(session, posts);
      await pumpEventQueue();
      expect(vm.posts, isNull);
      expect(posts.calls, isEmpty);
    });

    test('an answer for the tab the user left is dropped', () async {
      posts.saved_ = [_post('s')];
      vm = ProfileViewModel(session, posts);
      vm.selectTab(ProfileTab.saved);
      vm.selectTab(ProfileTab.posts);
      await pumpEventQueue();
      expect(vm.tab, ProfileTab.posts);
      expect(vm.posts?.map((p) => p.id), ['a', 'b']);
    });

    test('redraws when the profile changes', () async {
      vm = ProfileViewModel(session, posts);
      await pumpEventQueue();
      var count = 0;
      vm.addListener(() => count++);
      session.setMe(const Me(id: 'u1', username: 'minh', displayName: 'Minh T'));
      expect(count, 1);
      expect(vm.me?.displayName, 'Minh T');
    });
  });

  group('UserProfileViewModel (someone else)', () {
    late _Users users;
    late _Friends friends;
    late _Chat chat;
    late _Posts posts;
    late UserProfileViewModel vm;
    setUp(() {
      users = _Users();
      friends = _Friends();
      chat = _Chat();
      posts = _Posts()..mine = [_post('a')];
    });
    tearDown(() => vm.dispose());

    Future<void> open() async {
      vm = UserProfileViewModel(users, friends, posts, chat, 'u2');
      await pumpEventQueue();
    }

    test('loads the profile and the posts', () async {
      vm = UserProfileViewModel(users, friends, posts, chat, 'u2');
      expect(vm.state, isA<Loading<UserProfile>>());
      expect(vm.posts, isNull);
      await pumpEventQueue();
      expect((vm.state as Ready<UserProfile>).value.user.username, 'lan');
      expect(vm.posts?.map((p) => p.id), ['a']);
      expect(posts.calls, ['byAuthor:u2']);
    });

    test('a profile that cannot be loaded is a failure; failed posts are an empty grid', () async {
      users.failWith = ApiException(404, 'NOT_FOUND', 'No');
      posts.failWith = OfflineException();
      await open();
      expect(vm.state, isA<Failed<UserProfile>>());
      expect(vm.posts, isEmpty);
    });

    test('social actions call the friend repository and reload the profile', () async {
      await open();
      const u = UserProfile(
          user: PublicUser(id: 'u2', username: 'lan', displayName: 'Lan'), friendRequestId: 'r9', closeFriend: false);
      expect(await vm.addFriend(), isTrue);
      expect(await vm.removeFriend(), isTrue);
      expect(await vm.respond(u, true), isTrue);
      expect(await vm.respond(u, false), isTrue);
      expect(await vm.toggleCloseFriend(u), isTrue);
      expect(await vm.block(), isTrue);
      expect(await vm.unblock(), isTrue);
      expect(friends.calls, [
        'request:u2',
        'remove:u2',
        'respond:r9:true',
        'respond:r9:false',
        'setClose:u2:true',
        'block:u2',
        'unblock:u2',
      ]);
    });

    test('a refused action keeps the error', () async {
      await open();
      friends.failWith = ApiException(403, 'BLOCKED', 'Blocked');
      expect(await vm.addFriend(), isFalse);
      expect((vm.error as ApiException).code, 'BLOCKED');
    });

    test('openChat returns the direct conversation, or null with the error', () async {
      await open();
      expect((await vm.openChat())?.id, 'direct_u2');
      chat.failWith = OfflineException();
      expect(await vm.openChat(), isNull);
      expect(vm.error, isA<OfflineException>());
    });
  });

  group('EditProfileViewModel', () {
    late EditProfileViewModel vm;
    tearDown(() => vm.dispose());

    test('starts from the current profile', () {
      vm = EditProfileViewModel(auth, session);
      expect((vm.name, vm.bio, vm.email), ('Minh', 'hi', 'minh@example.com'));
      expect(vm.canSave, isTrue);
    });

    test('fills the fields when the profile arrives after opening (cold start)', () {
      session = FakeAccountSession();
      vm = EditProfileViewModel(auth, session);
      expect(vm.name, '');
      session.setMe(_me);
      expect((vm.name, vm.bio, vm.email), ('Minh', 'hi', 'minh@example.com'));
      vm.setName('Typed');
      session.setMe(const Me(id: 'u1', username: 'minh', displayName: 'Other'));
      expect(vm.name, 'Typed', reason: 'what the user typed is kept');
    });

    test('the email is read-only: it follows the profile and cannot be edited', () {
      vm = EditProfileViewModel(auth, session);
      expect(vm.email, 'minh@example.com');
      session.setMe(const Me(id: 'u1', username: 'minh', displayName: 'Minh'));
      expect(vm.email, '', reason: 'an account without email shows an empty field');
    });

    test('avatar: pick, remove, and a cancelled pick keeps the old photo', () {
      session = FakeAccountSession(const Me(id: 'u1', username: 'minh', displayName: 'Minh', avatarUrl: 'http://x/old.jpg'));
      vm = EditProfileViewModel(auth, session);
      expect(vm.preview?.avatarUrl, 'http://x/old.jpg');
      vm.startUpload();
      expect((vm.uploading, vm.canSave), (true, false));
      vm.finishUpload(null);
      expect(vm.avatarUrl, 'http://x/old.jpg');
      vm.startUpload();
      vm.finishUpload('http://x/new.jpg');
      expect(vm.avatarUrl, 'http://x/new.jpg');
      vm.removeAvatar();
      expect((vm.avatarUrl, vm.preview?.avatarUrl), (null, null));
    });

    test('the preview uses the typed name, or the saved one when it is empty', () {
      vm = EditProfileViewModel(auth, session);
      vm.setName('Minh T');
      expect(vm.preview?.displayName, 'Minh T');
      vm.setName('  ');
      expect(vm.preview?.displayName, 'Minh');
    });

    test('save sends the changes, stores the new profile and reloads', () async {
      vm = EditProfileViewModel(auth, session);
      vm.setName(' Minh T ');
      expect(await vm.save(), isTrue);
      expect(auth.calls, ['updateProfile:Minh T']);
      expect(session.me.value?.displayName, 'Minh T');
      expect(session.refreshed, 1);
      expect(vm.busy, isFalse);
    });

    test('a refused save keeps the error', () async {
      vm = EditProfileViewModel(auth, session);
      auth.failWith = ApiException(403, 'REAUTH_REQUIRED', 'Confirm');
      expect(await vm.save(), isFalse);
      expect((vm.error as ApiException).code, 'REAUTH_REQUIRED');
      expect(session.refreshed, 0);
    });

    test('save does nothing while an upload is running', () async {
      vm = EditProfileViewModel(auth, session);
      vm.startUpload();
      expect(await vm.save(), isFalse);
      expect(auth.calls, isEmpty);
    });
  });

  group('SettingsViewModel', () {
    var googleSignOuts = 0;
    late SettingsViewModel vm;
    setUp(() => googleSignOuts = 0);
    tearDown(() => vm.dispose());

    SettingsViewModel create() => SettingsViewModel(auth, session, googleSignOut: () async => googleSignOuts++);

    test('a password account can change its password; a Google-only one cannot', () {
      vm = create();
      expect((vm.canChangePassword, vm.reauthWithGoogle), (true, false));
      vm.dispose();
      session = FakeAccountSession(const Me(id: 'u1', username: 'minh', displayName: 'Minh', hasPassword: false));
      vm = create();
      expect((vm.canChangePassword, vm.reauthWithGoogle), (false, true));
    });

    test('redraws when the profile changes', () {
      vm = create();
      var count = 0;
      vm.addListener(() => count++);
      session.setMe(const Me(id: 'u1', username: 'minh', displayName: 'Minh 2'));
      expect(count, 1);
    });

    test('logout ends the session', () async {
      vm = create();
      await vm.logout();
      expect(session.loggedOut, 1);
    });

    test('deleting the account removes it, forgets Google and ends the session', () async {
      vm = create();
      expect(await vm.deleteAccount(password: 'pw'), isTrue);
      expect(auth.calls, ['deleteAccount']);
      expect((googleSignOuts, session.ended), (1, 1));
    });

    test('an empty password is sent as none (Google accounts confirm with a token)', () async {
      vm = create();
      expect(await vm.deleteAccount(password: '', idToken: 'tok'), isTrue);
    });

    test('a refused deletion keeps the session and the error', () async {
      vm = create();
      auth.failWith = ApiException(403, 'WRONG_PASSWORD', 'Wrong');
      expect(await vm.deleteAccount(password: 'bad'), isFalse);
      expect((vm.error as ApiException).code, 'WRONG_PASSWORD');
      expect((googleSignOuts, session.ended), (0, 0));
    });
  });

  group('ChangePasswordViewModel', () {
    late ChangePasswordViewModel vm;
    setUp(() => vm = ChangePasswordViewModel(auth));
    tearDown(() => vm.dispose());

    test('needs the current password and a new one of at least 8 characters', () async {
      expect(vm.canSubmit, isFalse);
      expect(await vm.submit(), isFalse);
      vm.setCurrent('old');
      vm.setNext('short');
      expect((vm.showNextError, vm.canSubmit), (true, false));
      vm.setNext('newsecret1');
      expect((vm.showNextError, vm.canSubmit), (false, true));
    });

    test('changes the password', () async {
      vm
        ..setCurrent('old')
        ..setNext('newsecret1');
      final sending = vm.submit();
      expect(vm.busy, isTrue);
      expect(await sending, isTrue);
      expect(auth.calls, ['changePassword']);
      expect(vm.busy, isFalse);
    });

    test('keeps the error when the current password is wrong', () async {
      vm
        ..setCurrent('bad')
        ..setNext('newsecret1');
      auth.failWith = ApiException(403, 'WRONG_PASSWORD', 'Wrong');
      expect(await vm.submit(), isFalse);
      expect((vm.error as ApiException).code, 'WRONG_PASSWORD');
    });
  });
}
