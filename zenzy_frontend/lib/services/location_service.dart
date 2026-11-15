import 'package:flutter/foundation.dart';

import '../models/lat_lon.dart';

/// Vị trí thiết bị và quyền vị trí (spec 4.5, lớp Service). Hiện thực thật là `Zenzy`
/// (`lib/data/session.dart`); unit test dùng một bản giả.
abstract interface class LocationService {
  /// Vị trí thiết bị gần nhất, null khi chưa có quyền vị trí.
  ValueListenable<LatLon?> get position;

  /// Vị trí thiết bị, hoặc tâm mặc định khi chưa biết.
  LatLon get center;

  Future<bool> hasLocationPermission();

  /// Xin quyền vị trí; true nếu được cấp.
  Future<bool> requestLocationPermission();

  Future<bool> gpsEnabled();

  /// Bắt đầu đọc vị trí nếu đã có quyền và đang đăng nhập.
  Future<void> startLocation();
}
