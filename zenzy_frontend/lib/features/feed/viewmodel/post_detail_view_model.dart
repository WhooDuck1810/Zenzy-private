import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart' show online;
import '../../../data/models.dart';
import '../data/post_repository.dart';
import 'post_actions.dart';

/// Chi tiết một bài đăng và các bình luận của nó (UC-21).
class PostDetailViewModel extends ChangeNotifier {
  PostDetailViewModel(this._repo, this.postId) : actions = PostActions(_repo) {
    _post = LoadVM<Post>(() async => online(await _repo.one(postId)))..addListener(_notify);
    // Bình luận tải riêng: lỗi ở đây không chặn việc xem bài.
    _repo.comments(postId).then((c) {
      _comments.addAll(c);
      _notify();
    }, onError: (_) {});
  }

  final PostRepository _repo;
  final String postId;

  /// Like, lưu và xoá cho bài này.
  final PostActions actions;

  late final LoadVM<Post> _post;
  final _comments = <Comment>[];

  /// Chữ đang gõ trong ô bình luận.
  String draft = '';
  bool sending = false;

  /// Lỗi của lần gửi bình luận gần nhất, null nếu thành công.
  Object? error;

  bool _disposed = false;

  Ui<Post> get state => _post.state;
  List<Comment> get comments => List.unmodifiable(_comments);
  bool get canSend => draft.trim().isNotEmpty && !sending;

  void setDraft(String v) {
    draft = v;
    _notify();
  }

  Future<void> reload() => _post.reload();

  /// Thay bài đang hiện bằng bản mới (sau khi like, lưu...).
  void replacePost(Post p) => _post.update((_) => p);

  /// Gửi bình luận đang gõ; thành công thì xoá ô nhập và tăng số bình luận của bài.
  Future<bool> sendComment() async {
    if (!canSend) return false;
    sending = true;
    error = null;
    _notify();
    try {
      final c = await _repo.comment(postId, draft.trim());
      _comments.add(c);
      draft = '';
      if (!_disposed) _post.update((p) => p.copyWith(commentCount: p.commentCount + 1));
      return true;
    } catch (e) {
      error = e;
      return false;
    } finally {
      sending = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _post.dispose();
    super.dispose();
  }
}
