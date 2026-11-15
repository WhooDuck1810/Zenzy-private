import '../../../data/models.dart';
import '../data/post_repository.dart';

/// Thao tác trên một bài đăng dùng chung cho bảng tin và màn chi tiết: like, lưu, xoá.
/// Like và lưu đổi giao diện ngay rồi mới gọi server; server từ chối thì trả lại như cũ.
class PostActions {
  PostActions(this._repo);
  final PostRepository _repo;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  /// [apply] nhận bài sau khi đổi (và bài gốc nếu phải hoàn tác).
  Future<bool> toggleLike(Post p, void Function(Post) apply) {
    final on = !p.likedByMe;
    return _optimistic(p, p.copyWith(likedByMe: on, likeCount: p.likeCount + (on ? 1 : -1)), apply, () => _repo.like(p.id, on));
  }

  Future<bool> toggleSave(Post p, void Function(Post) apply) {
    final on = !p.savedByMe;
    return _optimistic(p, p.copyWith(savedByMe: on), apply, () => _repo.save(p.id, on));
  }

  Future<bool> delete(Post p) async {
    error = null;
    try {
      await _repo.delete(p.id);
      return true;
    } catch (e) {
      error = e;
      return false;
    }
  }

  Future<bool> _optimistic(Post before, Post after, void Function(Post) apply, Future<void> Function() call) async {
    error = null;
    apply(after);
    try {
      await call();
      return true;
    } catch (e) {
      apply(before);
      error = e;
      return false;
    }
  }
}
