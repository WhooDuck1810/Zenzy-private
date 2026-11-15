import '../../../data/api.dart';
import '../../../data/models.dart';

/// Repository của miền Bảng tin (spec 4.5, COMP-07): bài đăng, like, lưu và bình luận.
class PostRepository {
  PostRepository(this._api);
  final Api _api;

  /// Idempotency key mới cho một lần đăng bài có thể thử lại (NFR-06).
  String newKey() => Api.newKey();

  Future<Fetched<Paged<Post>>> feed(String feed, String? cursor, double? lat, double? lng) {
    final q = {'feed': feed, 'latitude': lat, 'longitude': lng};
    Paged<Post> parse(Json j) => Paged.fromJson(j, Post.fromJson);
    if (cursor == null) return _api.getCached('feed_$feed', 'posts', parse, q);
    return _api.get('posts', {...q, 'cursor': cursor}).then((j) => online(parse(j)));
  }

  Future<Post> one(String id) async => Post.fromJson(await _api.get('posts/$id'));
  Future<List<Post>> byAuthor(String userId) async => Paged.fromJson(await _api.get('posts', {'author_id': userId}), Post.fromJson).items;
  Future<List<Post>> saved() async => Paged.fromJson(await _api.get('me/saved-posts'), Post.fromJson).items;
  Future<Post> create(String text, List<String> photos, String? place, double? lat, double? lng, String key) async => Post.fromJson(
      await _api.send('POST', 'posts',
          json: {'text': text, 'photo_urls': photos, 'place_name': place, 'latitude': lat, 'longitude': lng}, key: key));
  Future<Post> edit(String id, String text) async => Post.fromJson(await _api.send('PATCH', 'posts/$id', json: {'text': text}));
  Future<void> delete(String id) => _api.call('DELETE', 'posts/$id');
  Future<void> like(String id, bool on) => _api.call(on ? 'PUT' : 'DELETE', 'posts/$id/like');
  Future<void> save(String id, bool on) => _api.call(on ? 'PUT' : 'DELETE', 'posts/$id/save');
  Future<List<Comment>> comments(String id) async => Paged.fromJson(await _api.get('posts/$id/comments'), Comment.fromJson).items;
  Future<Comment> comment(String id, String text) async => Comment.fromJson(await _api.send('POST', 'posts/$id/comments', json: {'text': text}));
}
