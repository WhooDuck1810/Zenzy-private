import 'package:flutter/foundation.dart';

import '../../../data/models.dart';

/// Phần của phiên đăng nhập mà các màn hồ sơ và cài đặt cần. Hiện thực thật là `Zenzy`
/// (`lib/data/session.dart`); unit test dùng một bản giả.
abstract interface class AccountSession {
  /// Hồ sơ của người đang đăng nhập; null khi chưa tải xong.
  ValueListenable<Me?> get me;

  void setMe(Me profile);

  /// Tải lại hồ sơ và cài đặt quyền riêng tư từ server.
  Future<void> refreshMe();

  /// Đăng xuất: thu hồi refresh token trên server rồi kết thúc phiên trên máy.
  Future<void> logout();

  /// Kết thúc phiên trên máy mà không gọi server (sau khi tài khoản đã bị xoá).
  Future<void> endSession();
}
