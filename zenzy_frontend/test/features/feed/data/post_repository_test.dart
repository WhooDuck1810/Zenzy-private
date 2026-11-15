import 'package:flutter_test/flutter_test.dart';
import 'package:zenzy_frontend/features/feed/data/post_repository.dart';

import '../../../support/fake_api.dart';

const _user = {'id': 'u2', 'username': 'lan', 'display_name': 'Lan'};
const _post = {'id': 'p1', 'text': 'hi', 'created_at': '2026-11-15T00:00:00Z', 'like_count': 2, 'author': _user};

Map<String, dynamic> _page(List<Map<String, dynamic>> items, [String? next]) => {'items': items, 'next_cursor': next};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApi api;
  setUp(() => api = FakeApi());

  (String, String) sent([int i = 0]) => (api.sent[i].method, api.sent[i].path);

  group('PostRepository (UC-21)', () {
    late PostRepository repo;
    setUp(() => repo = PostRepository(api));

    test('the first feed page and later pages use the cursor', () async {
      api.response = _page([_post], 'c2');
      final first = await repo.feed('FRIENDS', null, 10.8, 106.7);
      expect(sent(), ('GET', 'posts'));
      expect(api.sent[0].query, {'feed': 'FRIENDS', 'latitude': 10.8, 'longitude': 106.7});
      expect((first.value.items.single.likeCount, first.value.nextCursor), (2, 'c2'));

      api.response = _page([]);
      final next = await repo.feed('FRIENDS', 'c2', 10.8, 106.7);
      expect(api.sent[1].query?['cursor'], 'c2');
      expect((next.offline, next.value.nextCursor), (false, null));
      expect(next.value.items, isEmpty);
    });

    test('one, byAuthor and saved', () async {
      api.response = _post;
      expect((await repo.one('p1')).author?.username, 'lan');
      api.response = _page([_post]);
      await repo.byAuthor('u2');
      await repo.saved();
      expect(sent(0), ('GET', 'posts/p1'));
      expect(api.sent[1].query, {'author_id': 'u2'});
      expect(sent(2), ('GET', 'me/saved-posts'));
    });

    test('create sends the idempotency key (NFR-06); edit and delete', () async {
      api.response = _post;
      await repo.create('hi', ['http://x/1.jpg'], 'Cafe', 10.8, 106.7, 'k1');
      expect(sent(), ('POST', 'posts'));
      expect(api.sent[0].key, 'k1');
      expect(api.sent[0].json, {'text': 'hi', 'photo_urls': ['http://x/1.jpg'], 'place_name': 'Cafe', 'latitude': 10.8, 'longitude': 106.7});
      await repo.edit('p1', 'new');
      await repo.delete('p1');
      expect(sent(1), ('PATCH', 'posts/p1'));
      expect(api.sent[1].json, {'text': 'new'});
      expect(sent(2), ('DELETE', 'posts/p1'));
    });

    test('like and save turn on with PUT and off with DELETE', () async {
      await repo.like('p1', true);
      await repo.like('p1', false);
      await repo.save('p1', true);
      await repo.save('p1', false);
      expect([for (var i = 0; i < 4; i++) sent(i)],
          [('PUT', 'posts/p1/like'), ('DELETE', 'posts/p1/like'), ('PUT', 'posts/p1/save'), ('DELETE', 'posts/p1/save')]);
    });

    test('comments and comment', () async {
      api.response = _page([
        {'id': 'cm1', 'text': 'nice', 'created_at': 'x', 'author': _user},
      ]);
      expect((await repo.comments('p1')).single.text, 'nice');
      api.response = {'id': 'cm2', 'text': 'wow', 'created_at': 'x'};
      final c = await repo.comment('p1', 'wow');
      expect(sent(0), ('GET', 'posts/p1/comments'));
      expect(sent(1), ('POST', 'posts/p1/comments'));
      expect(api.sent[1].json, {'text': 'wow'});
      expect((c.id, c.author), ('cm2', null));
    });
  });

  test('newKey gives a different key each time', () {
    final repo = PostRepository(api);
    expect(repo.newKey(), isNot(repo.newKey()));
  });
}
