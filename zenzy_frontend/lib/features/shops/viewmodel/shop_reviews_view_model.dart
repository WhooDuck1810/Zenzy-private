import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models.dart';
import '../data/shop_repository.dart';

/// Kết quả của việc lưu đánh giá, để màn hình báo cho người dùng.
enum ReviewSaveOutcome { visible, waitingForReview, failed }

/// Đánh giá của một cửa hàng: tóm tắt số sao, đánh giá của mình (viết, sửa, xoá) và danh sách đánh giá.
class ShopReviewsViewModel extends ChangeNotifier {
  ShopReviewsViewModel(this._repo, this.shopId) {
    reload();
  }

  final ShopRepository _repo;
  final String shopId;

  Ui<ReviewPage> state = const Loading();
  bool loadingMore = false;

  /// Bản nháp trong sheet viết đánh giá. 0 sao = chưa chọn.
  int draftRating = 0;
  String draftText = '';
  bool busy = false;
  Object? error;
  bool _disposed = false;
  int _generation = 0;

  ReviewPage? get page => switch (state) { Ready<ReviewPage>(:final value) => value, _ => null };
  Review? get mine => page?.mine;
  bool get canSave => draftRating >= 1 && draftRating <= 5 && draftText.trim().length <= 500 && !busy;

  Future<void> reload() async {
    final gen = ++_generation;
    try {
      final p = await _repo.reviews(shopId);
      if (_disposed || gen != _generation) return;
      _set(Ready(p));
    } catch (e) {
      if (_disposed || gen != _generation) return;
      if (state is! Ready<ReviewPage>) _set(Failed(e));
    }
  }

  /// Trang đánh giá tiếp theo.
  Future<void> loadMore() async {
    final p = page;
    final cursor = p?.nextCursor;
    if (p == null || cursor == null || loadingMore) return;
    loadingMore = true;
    _notify();
    try {
      final next = await _repo.reviews(shopId, cursor: cursor);
      if (_disposed) return;
      _set(Ready(p.copyWith(items: [...p.items, ...next.items], nextCursor: next.nextCursor)));
    } catch (e) {
      error = e;
    } finally {
      loadingMore = false;
      _notify();
    }
  }

  /// Mở sheet viết/sửa: điền sẵn đánh giá cũ, hoặc số sao vừa chạm.
  void startDraft([int rating = 0]) {
    final m = mine;
    draftRating = rating > 0 ? rating : (m?.rating ?? 0);
    draftText = m?.text ?? '';
    error = null;
    _notify();
  }

  void setDraftRating(int r) {
    draftRating = r.clamp(1, 5);
    _notify();
  }

  void setDraftText(String t) {
    draftText = t;
    _notify();
  }

  Future<ReviewSaveOutcome> save() async {
    if (!canSave) return ReviewSaveOutcome.failed;
    busy = true;
    error = null;
    _notify();
    try {
      final saved = await _repo.saveReview(shopId, draftRating, draftText.trim());
      await reload();
      return saved.status == 'PENDING' ? ReviewSaveOutcome.waitingForReview : ReviewSaveOutcome.visible;
    } catch (e) {
      error = e;
      return ReviewSaveOutcome.failed;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<bool> delete() async {
    if (busy) return false;
    busy = true;
    error = null;
    _notify();
    try {
      await _repo.deleteReview(shopId);
      await reload();
      return true;
    } catch (e) {
      error = e;
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _set(Ui<ReviewPage> s) {
    state = s;
    _notify();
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
