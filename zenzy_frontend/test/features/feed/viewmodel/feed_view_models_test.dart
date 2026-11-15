import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/core/state/load_state.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/feed/data/post_repository.dart';
import 'package:zenzy_frontend/features/feed/viewmodel/create_post_view_model.dart';
import 'package:zenzy_frontend/features/feed/viewmodel/feed_view_model.dart';
import 'package:zenzy_frontend/features/feed/viewmodel/post_actions.dart';
import 'package:zenzy_frontend/features/feed/viewmodel/post_detail_view_model.dart';

import '../../map/fakes.dart' show FakeLocationService;

Post aPost(String id, {int likes = 0, bool liked = false, bool saved = false, int comments = 0}) =>
    Post(id: id, text: 'post $id', createdAt: '2026-11-15T10:00:00Z', likeCount: likes, likedByMe: liked, savedByMe: saved, commentCount: comments);

/// Repository giả: ghi lại các lần gọi và trả dữ liệu dựng sẵn, không chạm tới mạng.
class FakePostRepository implements PostRepository {
  /// Các trang của bảng tin theo con trỏ; khoá null là trang đầu.
  final pages = <String?, Paged<Post>>{null: const Paged([], null)};
  bool offline = false;
  Post post = aPost('p1');
  List<Comment> commentList = const [];
  Object? failWith;
  final failOn = <String, Object>{};
  final calls = <String>[];
  final keys = <String>[];
  int _keys = 0;

  /// Khi khác null, lần gọi `feed` kế tiếp chờ tới khi nó hoàn tất.
  Completer<void>? gate;

  void _record(String name, [String detail = '']) {
    calls.add(detail.isEmpty ? name : '$name:$detail');
    final e = failOn[name] ?? failWith;
    if (e != null) throw e;
  }

  @override
  String newKey() => 'key${++_keys}';

  @override
  Future<Fetched<Paged<Post>>> feed(String feed, String? cursor, double? lat, double? lng) async {
    _record('feed', '$feed|$cursor|$lat,$lng');
    final g = gate;
    gate = null;
    if (g != null) await g.future;
    return Fetched(pages[cursor] ?? const Paged([], null), offline: offline);
  }

  @override
  Future<Post> one(String id) async {
    _record('one', id);
    return post;
  }

  @override
  Future<List<Post>> byAuthor(String userId) => throw UnimplementedError();

  @override
  Future<List<Post>> saved() => throw UnimplementedError();

  @override
  Future<Post> create(String text, List<String> photos, String? place, double? lat, double? lng, String key) async {
    keys.add(key);
    _record('create', '$text|${photos.join(',')}|$place|$lat,$lng');
    return post;
  }

  @override
  Future<Post> edit(String id, String text) async {
    _record('edit', '$id|$text');
    return post;
  }

  @override
  Future<void> delete(String id) async => _record('delete', id);

  @override
  Future<void> like(String id, bool on) async => _record('like', '$id|$on');

  @override
  Future<void> save(String id, bool on) async => _record('save', '$id|$on');

  @override
  Future<List<Comment>> comments(String id) async {
    _record('comments', id);
    return commentList;
  }

  @override
  Future<Comment> comment(String id, String text) async {
    _record('comment', '$id|$text');
    return Comment(id: 'c${calls.length}', text: text, createdAt: 'now');
  }
}

void main() {
  late FakePostRepository repo;
  late FakeLocationService location;

  setUp(() {
    repo = FakePostRepository();
    location = FakeLocationService();
  });

  group('PostActions', () {
    late PostActions actions;
    late List<Post> applied;
    setUp(() {
      actions = PostActions(repo);
      applied = [];
    });

    test('like shows at once, then tells the server', () async {
      expect(await actions.toggleLike(aPost('p1', likes: 2), applied.add), isTrue);
      expect((applied.single.likedByMe, applied.single.likeCount), (true, 3));
      expect(repo.calls, ['like:p1|true']);
    });

    test('unlike lowers the count', () async {
      await actions.toggleLike(aPost('p1', likes: 3, liked: true), applied.add);
      expect((applied.single.likedByMe, applied.single.likeCount), (false, 2));
      expect(repo.calls, ['like:p1|false']);
    });

    test('a rejected like is undone and the error kept', () async {
      repo.failWith = OfflineException();
      final p = aPost('p1', likes: 2);
      expect(await actions.toggleLike(p, applied.add), isFalse);
      expect(applied, hasLength(2));
      expect(identical(applied.last, p), isTrue);
      expect(actions.error, isA<OfflineException>());
    });

    test('save toggles and is undone on failure', () async {
      expect(await actions.toggleSave(aPost('p1'), applied.add), isTrue);
      expect(applied.single.savedByMe, isTrue);
      await actions.toggleSave(aPost('p1', saved: true), applied.add);
      expect(repo.calls, ['save:p1|true', 'save:p1|false']);
      repo.failWith = OfflineException();
      applied.clear();
      expect(await actions.toggleSave(aPost('p1'), applied.add), isFalse);
      expect(applied.last.savedByMe, isFalse);
    });

    test('delete', () async {
      expect(await actions.delete(aPost('p1')), isTrue);
      expect(repo.calls, ['delete:p1']);
      repo.failWith = ApiException(403, 'FORBIDDEN', 'No');
      expect(await actions.delete(aPost('p1')), isFalse);
      expect(actions.error, isA<ApiException>());
    });
  });

  group('FeedViewModel', () {
    late FeedViewModel vm;
    tearDown(() => vm.dispose());

    Future<void> open() async {
      vm = FeedViewModel(repo, location);
      await pumpEventQueue();
    }

    test('loads the first page of For You around the device', () async {
      repo.pages[null] = Paged([aPost('p1'), aPost('p2')], 'c2');
      vm = FeedViewModel(repo, location);
      expect(vm.loading, isTrue);
      await pumpEventQueue();
      expect(repo.calls, ['feed:FOR_YOU|null|10.8,106.7']);
      expect(vm.loading, isFalse);
      expect(vm.posts.map((p) => p.id), ['p1', 'p2']);
      expect((vm.hasMore, vm.offline, vm.loadError), (true, false, null));
    });

    test('loadMore follows the cursor, skips duplicates and stops at the end', () async {
      repo.pages[null] = Paged([aPost('p1'), aPost('p2')], 'c2');
      repo.pages['c2'] = Paged([aPost('p2'), aPost('p3')], null);
      await open();
      await vm.loadMore();
      expect(vm.posts.map((p) => p.id), ['p1', 'p2', 'p3']);
      expect(vm.hasMore, isFalse);
      repo.calls.clear();
      await vm.loadMore();
      expect(repo.calls, isEmpty);
    });

    test('loadMore does not run twice at once and stops quietly on an error', () async {
      repo.pages[null] = Paged([aPost('p1')], 'c2');
      await open();
      repo.calls.clear();
      await Future.wait([vm.loadMore(), vm.loadMore()]);
      expect(repo.calls, hasLength(1));

      await vm.reload();
      repo.failWith = OfflineException();
      await vm.loadMore();
      expect(vm.loadError, isNull);
      expect(vm.hasMore, isTrue, reason: 'the next scroll can try again');
    });

    test('each tab loads its own feed; picking the same tab does nothing', () async {
      await open();
      repo.calls.clear();
      vm.selectTab(FeedTab.forYou);
      expect(repo.calls, isEmpty);
      vm.selectTab(FeedTab.friends);
      await pumpEventQueue();
      vm.selectTab(FeedTab.nearby);
      await pumpEventQueue();
      expect(repo.calls, ['feed:FOLLOWING|null|10.8,106.7', 'feed:NEARBY|null|10.8,106.7']);
    });

    test('a slow answer for the previous tab is dropped', () async {
      await open();
      final slow = Completer<void>();
      repo
        ..gate = slow
        ..pages[null] = Paged([aPost('old')], null);
      vm.selectTab(FeedTab.friends);
      await pumpEventQueue();
      repo.pages[null] = Paged([aPost('new')], null);
      vm.selectTab(FeedTab.nearby);
      await pumpEventQueue();
      slow.complete();
      await pumpEventQueue();
      expect(vm.posts.map((p) => p.id), ['new']);
      expect(vm.tab, FeedTab.nearby);
    });

    test('shows the error, then recovers on reload', () async {
      repo.failWith = OfflineException();
      await open();
      expect(vm.loadError, isA<OfflineException>());
      expect(offlineStatus.value, isTrue);
      repo
        ..failWith = null
        ..offline = true;
      await vm.reload();
      expect((vm.loadError, vm.offline), (null, true));
    });

    test('refresh keeps the list on screen while loading', () async {
      repo.pages[null] = Paged([aPost('p1')], null);
      await open();
      final r = vm.refresh();
      expect((vm.loading, vm.posts.length), (false, 1));
      await r;
    });

    test('replace swaps one post; remove drops it', () async {
      repo.pages[null] = Paged([aPost('p1'), aPost('p2')], null);
      await open();
      var count = 0;
      vm.addListener(() => count++);
      vm.replace(aPost('p2', likes: 9));
      vm.replace(aPost('missing'));
      expect(vm.posts.last.likeCount, 9);
      expect(count, 1);
      vm.remove('p1');
      expect(vm.posts.map((p) => p.id), ['p2']);
    });

    test('like from the feed updates the post in the list', () async {
      repo.pages[null] = Paged([aPost('p1', likes: 1)], null);
      await open();
      await vm.actions.toggleLike(vm.posts.single, vm.replace);
      expect((vm.posts.single.likedByMe, vm.posts.single.likeCount), (true, 2));
    });

    test('delete removes the post only when the server agrees', () async {
      repo.pages[null] = Paged([aPost('p1')], null);
      await open();
      repo.failOn['delete'] = OfflineException();
      expect(await vm.delete(vm.posts.single), isFalse);
      expect(vm.posts, hasLength(1));
      repo.failOn.clear();
      expect(await vm.delete(vm.posts.single), isTrue);
      expect(vm.posts, isEmpty);
    });
  });

  group('CreatePostViewModel', () {
    late CreatePostViewModel vm;
    tearDown(() => vm.dispose());

    test('needs text or a photo', () {
      vm = CreatePostViewModel(repo, location);
      expect(vm.canSubmit, isFalse);
      vm.setText('   ');
      expect(vm.canSubmit, isFalse);
      vm.setText('hello');
      expect(vm.canSubmit, isTrue);
      vm.setText('');
      expect(vm.startUpload(), isTrue);
      vm.finishUpload('http://x/1.jpg');
      expect(vm.canSubmit, isTrue);
    });

    test('submit does nothing while the form is empty', () async {
      vm = CreatePostViewModel(repo, location);
      expect(await vm.submit(), isFalse);
      expect(repo.calls, isEmpty);
    });

    test('up to 4 photos; nothing can be posted while one is uploading', () {
      vm = CreatePostViewModel(repo, location)..setText('hi');
      for (var i = 1; i <= 4; i++) {
        expect(vm.startUpload(), isTrue);
        expect(vm.uploading, isTrue);
        expect(vm.canSubmit, isFalse);
        expect(vm.startUpload(), isFalse, reason: 'one upload at a time');
        vm.finishUpload('http://x/$i.jpg');
      }
      expect(vm.photos, hasLength(4));
      expect(vm.canAddPhoto, isFalse);
      expect(vm.startUpload(), isFalse);
      vm.removePhotoAt(0);
      expect(vm.photos.first, 'http://x/2.jpg');
      expect(vm.canAddPhoto, isTrue);
    });

    test('a cancelled or failed upload adds nothing; the message is kept until the next try', () {
      vm = CreatePostViewModel(repo, location);
      vm.startUpload();
      vm.finishUpload(null);
      expect(vm.photos, isEmpty);
      expect((vm.uploading, vm.uploadError), (false, null));
      vm.startUpload();
      vm.finishUpload(null, errorMessage: 'Upload failed');
      expect(vm.uploadError, 'Upload failed');
      vm.startUpload();
      expect(vm.uploadError, isNull);
      vm.finishUpload(null);
    });

    test('the counter warns at 500 characters', () {
      vm = CreatePostViewModel(repo, location)..setText('x' * 499);
      expect(vm.atLimit, isFalse);
      vm.setText('x' * 500);
      expect(vm.atLimit, isTrue);
    });

    test('creates a post with trimmed text, photos and place, without location by default', () async {
      vm = CreatePostViewModel(repo, location)
        ..setText(' hello ')
        ..setPlaceName(' Cafe ');
      vm.startUpload();
      vm.finishUpload('http://x/1.jpg');
      expect(await vm.submit(), isTrue);
      expect(repo.calls, ['create:hello|http://x/1.jpg|Cafe|null,null']);
      expect((vm.busy, vm.error), (false, null));
    });

    test('attaching the location sends the device area; an empty place is sent as null', () async {
      vm = CreatePostViewModel(repo, location)
        ..setText('hello')
        ..setAttachLocation(true);
      await vm.submit();
      expect(repo.calls, ['create:hello||null|10.8,106.7']);
    });

    test('a rejected post keeps the draft and retries with the same key (BR-01, NFR-06)', () async {
      vm = CreatePostViewModel(repo, location)..setText('hello');
      repo.failWith = ApiException(422, 'BANNED_KEYWORD', 'Banned');
      expect(await vm.submit(), isFalse);
      expect((vm.error as ApiException).code, 'BANNED_KEYWORD');
      expect(vm.text, 'hello');
      repo.failWith = null;
      expect(await vm.submit(), isTrue);
      expect(repo.keys[0], repo.keys[1]);
      await vm.submit();
      expect(repo.keys[2], isNot(repo.keys[1]), reason: 'a new post gets a new key');
    });

    test('editing only changes the text', () async {
      vm = CreatePostViewModel(repo, location, editingId: 'p1', initialText: 'old');
      expect((vm.editing, vm.text), (true, 'old'));
      vm.setText(' new ');
      expect(await vm.submit(), isTrue);
      expect(repo.calls, ['edit:p1|new']);
    });
  });

  group('PostDetailViewModel', () {
    late PostDetailViewModel vm;
    tearDown(() => vm.dispose());

    Future<void> open() async {
      vm = PostDetailViewModel(repo, 'p1');
      await pumpEventQueue();
    }

    test('loads the post and its comments', () async {
      repo
        ..post = aPost('p1', comments: 1)
        ..commentList = const [Comment(id: 'c1', text: 'nice', createdAt: 'x')];
      vm = PostDetailViewModel(repo, 'p1');
      expect(vm.state, isA<Loading<Post>>());
      await pumpEventQueue();
      expect(vm.state, isA<Ready<Post>>());
      expect(vm.comments.single.text, 'nice');
      expect(repo.calls, containsAll(['one:p1', 'comments:p1']));
    });

    test('a failed comment load still shows the post; a failed post shows the error', () async {
      repo.failOn['comments'] = OfflineException();
      await open();
      expect(vm.state, isA<Ready<Post>>());
      expect(vm.comments, isEmpty);
      vm.dispose();

      repo.failOn['one'] = OfflineException();
      await open();
      expect(vm.state, isA<Failed<Post>>());
      repo.failOn.clear();
      await vm.reload();
      expect(vm.state, isA<Ready<Post>>());
    });

    test('the draft decides whether Send is enabled', () async {
      await open();
      expect(vm.canSend, isFalse);
      expect(await vm.sendComment(), isFalse);
      vm.setDraft('  ');
      expect(vm.canSend, isFalse);
      vm.setDraft(' wow ');
      expect(vm.canSend, isTrue);
    });

    test('sending adds the comment, clears the box and bumps the count', () async {
      repo.post = aPost('p1', comments: 2);
      await open();
      vm.setDraft(' wow ');
      final sending = vm.sendComment();
      expect(vm.sending, isTrue);
      expect(vm.canSend, isFalse);
      expect(await sending, isTrue);
      expect(repo.calls.last, 'comment:p1|wow');
      expect(vm.comments.single.text, 'wow');
      expect(vm.draft, '');
      expect((vm.state as Ready<Post>).value.commentCount, 3);
      expect(vm.sending, isFalse);
    });

    test('a rejected comment stays in the box with the error', () async {
      await open();
      vm.setDraft('wow');
      repo.failOn['comment'] = ApiException(422, 'BANNED_KEYWORD', 'Banned');
      expect(await vm.sendComment(), isFalse);
      expect(vm.draft, 'wow');
      expect(vm.comments, isEmpty);
      expect((vm.error as ApiException).code, 'BANNED_KEYWORD');
    });

    test('like on the detail screen updates the post shown', () async {
      repo.post = aPost('p1', likes: 4);
      await open();
      final p = (vm.state as Ready<Post>).value;
      await vm.actions.toggleLike(p, vm.replacePost);
      expect((vm.state as Ready<Post>).value.likeCount, 5);
    });
  });
}
