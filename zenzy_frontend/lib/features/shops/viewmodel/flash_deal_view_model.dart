import 'package:flutter/foundation.dart';

import '../data/shop_repository.dart';

/// Số giờ một flash deal có thể chạy.
const dealDurations = [1, 2, 4, 8, 24];

/// UC-15: tạo flash deal. Deal bắt đầu ngay và kết thúc sau số giờ đã chọn.
class FlashDealViewModel extends ChangeNotifier {
  FlashDealViewModel(this._repo, this.shopId, {DateTime Function() now = DateTime.now}) : _now = now;

  final ShopRepository _repo;
  final String shopId;
  final DateTime Function() _now;

  String title = '';
  String discount = '';
  int hours = dealDurations.first;
  bool busy = false;

  /// Lỗi của lần gửi gần nhất, null nếu chưa có.
  Object? error;

  bool _disposed = false;

  bool get canSubmit => title.trim().length >= 2 && discount.trim().isNotEmpty;

  /// Thời điểm deal kết thúc nếu đăng ngay bây giờ (giờ máy).
  DateTime get endsAt => _now().add(Duration(hours: hours));

  void setTitle(String v) => _change(() => title = v);
  void setDiscount(String v) => _change(() => discount = v);
  void setHours(int h) => _change(() => hours = h);

  /// Đăng deal. Trả về true nếu thành công.
  Future<bool> submit() async {
    if (!canSubmit || busy) return false;
    busy = true;
    error = null;
    _notify();
    try {
      await _repo.createDeal(shopId, title.trim(), discount.trim(), null, endsAt.toUtc().toIso8601String());
      return true;
    } catch (e) {
      error = e;
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _change(VoidCallback f) {
    f();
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
