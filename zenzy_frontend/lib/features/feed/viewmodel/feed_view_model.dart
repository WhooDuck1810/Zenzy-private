import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart';
import '../../../data/models.dart';
import '../../../services/location_service.dart';
import '../data/post_repository.dart';
import 'post_actions.dart';

enum FeedTab {
  forYou('FOR_YOU'),
  friends('FOLLOWING'),
  nearby('NEARBY');

  const FeedTab(this.code);

  /// Giá trị gửi cho API.
  final String code;
}

/// Bảng tin phân trang theo con trỏ (UC-21): 20 bài mới nhất, cuộn tới cuối thì tải 20 bài tiếp.
class FeedViewModel extends ChangeNotifier {
  FeedViewModel(this._repo, this._location) : actions = PostActions(_repo) {
    reload();
  }

  final PostRepository _repo;
  final LocationService _location;

  /// Like, lưu và xoá cho các bài trong danh sách.
  final PostActions actions;

  FeedTab tab = FeedTab.forYou;
  final _posts = <Post>[];
  bool loading = true;

  /// Lỗi của lần tải trang đầu, null nếu tải được.
  Object? loadError;

  /// Dữ liệu đang hiện lấy từ bộ nhớ đệm vì mất mạng (NFR-05).
  bool offline = false;

  String? _cursor;
  bool _loadingMore = false;
  bool _disposed = false;

  List<Post> get posts => List.unmodifiable(_posts);

  /// Còn trang tiếp theo để tải.
  bool get hasMore => _cursor != null;

  void selectTab(FeedTab t) {
    if (t == tab) return;
    tab = t;
    reload();
  }

  /// Tải trang đầu. [silent]: giữ danh sách đang hiện trong lúc tải (kéo để làm mới).
  Future<void> reload({bool silent = false}) async {
    if (!silent) {
      loading = true;
      loadError = null;
      _notify();
    }
    final which = tab;
    final c = _location.center;
    try {
      final f = await _repo.feed(which.code, null, c.latitude, c.longitude);
      // Người dùng đã đổi tab trong lúc chờ: bỏ kết quả cũ.
      if (_disposed || which != tab) return;
      _posts
        ..clear()
        ..addAll(f.value.items);
      _cursor = f.value.nextCursor;
      offline = f.offline;
      loadError = null;
    } catch (e) {
      if (e is OfflineException) offlineStatus.value = true;
      if (_disposed || which != tab) return;
      loadError = e;
    }
    loading = false;
    _notify();
  }

  Future<void> refresh() => reload(silent: true);

  /// Tải trang kế tiếp. Không làm gì nếu đã hết hoặc đang tải.
  Future<void> loadMore() async {
    final cursor = _cursor;
    if (cursor == null || _loadingMore) return;
    _loadingMore = true;
    final which = tab;
    final c = _location.center;
    try {
      final f = await _repo.feed(which.code, cursor, c.latitude, c.longitude);
      if (_disposed || which != tab) return;
      final have = {for (final p in _posts) p.id};
      _posts.addAll(f.value.items.where((n) => !have.contains(n.id)));
      _cursor = f.value.nextCursor;
      _notify();
    } catch (_) {
      // Tải thêm là tuỳ chọn; lỗi thì dừng ở những gì đang có và thử lại ở lần cuộn sau.
    } finally {
      _loadingMore = false;
    }
  }

  /// Thay một bài trong danh sách bằng bản mới (sau khi like, lưu...).
  void replace(Post p) {
    final i = _posts.indexWhere((x) => x.id == p.id);
    if (i < 0) return;
    _posts[i] = p;
    _notify();
  }

  /// Gỡ một bài khỏi danh sách (đã xoá, hoặc vừa báo cáo).
  void remove(String id) {
    _posts.removeWhere((p) => p.id == id);
    _notify();
  }

  /// Xoá bài của mình rồi gỡ khỏi danh sách.
  Future<bool> delete(Post p) async {
    final ok = await actions.delete(p);
    if (ok && !_disposed) remove(p.id);
    return ok;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
