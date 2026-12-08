import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart' show online;
import '../../../data/models.dart';
import '../data/shop_repository.dart';

/// Cửa hàng của người dùng với trạng thái duyệt, deal đang chạy và lý do bị từ chối (UC-14, UC-15).
class MyShopViewModel extends ChangeNotifier {
  MyShopViewModel(this._repo) {
    _shops = LoadVM<List<Shop>>(() async => online(await _repo.mine()))..addListener(_onShops);
  }

  final ShopRepository _repo;
  late final LoadVM<List<Shop>> _shops;
  final _deals = <String, List<Deal>>{};
  bool _disposed = false;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  Ui<List<Shop>> get state => _shops.state;
  List<Shop> get shops => _shops.value ?? const [];

  /// Deal đang chạy của một cửa hàng; rỗng khi chưa tải xong hoặc cửa hàng chưa được duyệt.
  List<Deal> dealsOf(String shopId) => _deals[shopId] ?? const [];

  Future<void> reload({bool silent = false}) => _shops.reload(silent: silent);

  void _onShops() {
    if (_shops.state is Ready<List<Shop>>) {
      for (final s in shops) {
        // Chỉ cửa hàng đã duyệt mới có deal.
        if (s.status == 'APPROVED') _loadDeals(s.id);
      }
    }
    _notify();
  }

  Future<void> _loadDeals(String shopId) async {
    try {
      final d = await _repo.deals(shopId);
      if (_disposed) return;
      _deals[shopId] = d;
      _notify();
    } catch (_) {
      // Không tải được deal thì thẻ cửa hàng vẫn hiện, chỉ thiếu phần deal.
    }
  }

  /// Kết thúc sớm một deal rồi tải lại deal của cửa hàng đó.
  Future<bool> endDeal(String shopId, String dealId) async {
    error = null;
    try {
      await _repo.endDeal(shopId, dealId);
      await _loadDeals(shopId);
      return true;
    } catch (e) {
      error = e;
      return false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _shops.dispose();
    super.dispose();
  }
}
