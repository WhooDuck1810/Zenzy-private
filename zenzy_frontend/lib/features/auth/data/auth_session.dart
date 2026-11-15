import '../../../data/models.dart';

/// Phần của phiên đăng nhập mà các ViewModel tài khoản cần tới. Phiên thật là `Zenzy`
/// (`lib/data/session.dart`); unit test dùng một bản giả.
abstract interface class AuthSession {
  /// Lưu token và bắt đầu phiên sau khi đăng nhập thành công (UC-01 bước 5).
  Future<void> onAuthenticated(AuthResponse r);

  /// Cập nhật hồ sơ của người đang đăng nhập.
  void setMe(Me profile);

  /// Tải lại hồ sơ và cài đặt quyền riêng tư từ server.
  Future<void> refreshMe();
}
