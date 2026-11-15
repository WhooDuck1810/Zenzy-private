import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart' show online;
import '../../../data/models.dart';
import '../../../models/lat_lon.dart';
import '../../../services/location_service.dart';
import '../data/shop_repository.dart';

/// UC-12 hồ sơ và menu cửa hàng, UC-13 flash deal đang chạy.
class ShopDetailViewModel extends ChangeNotifier {
  ShopDetailViewModel(ShopRepository repo, this._location, this.shopId) {
    _shop = LoadVM<Shop>(() async => online(await repo.detail(shopId)))..addListener(notifyListeners);
  }

  final LocationService _location;
  final String shopId;
  late final LoadVM<Shop> _shop;

  Ui<Shop> get state => _shop.state;

  Future<void> reload() => _shop.reload();

  /// Khoảng cách (mét) từ thiết bị tới cửa hàng.
  double distanceTo(Shop s) => LatLon(s.latitude, s.longitude).distanceTo(_location.center);

  /// Chủ cửa hàng chỉ tạo được flash deal khi cửa hàng đã được duyệt.
  static bool canCreateDeal(Shop s) => s.isOwner && s.status == 'APPROVED';

  /// Lý do bị từ chối chỉ hiện cho chủ cửa hàng.
  static bool showRejection(Shop s) => s.isOwner && s.rejectReason != null;

  @override
  void dispose() {
    _shop.dispose();
    super.dispose();
  }
}
