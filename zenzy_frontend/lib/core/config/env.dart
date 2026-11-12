/// Cấu hình phía client, đổi khi build bằng `--dart-define`:
///
/// ```bash
/// flutter run --dart-define=API_BASE_URL=https://zenzy.dpdns.org/v1
/// ```
class Env {
  /// Địa chỉ REST API (server theo spec, prefix `/v1`). Mặc định: server chạy trên máy tính,
  /// nhìn từ Android emulator (10.0.2.2 = máy tính), cổng 3100 như `zenzy_backend/.env.example`.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:3100/v1');

  /// Web OAuth client ID cho đăng nhập Google. Để trống = nút Google báo chưa cấu hình (giống app Kotlin).
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  /// Thảo Điền, TP.HCM: tâm bản đồ khi chưa biết vị trí thiết bị.
  static const homeLat = 10.8035;
  static const homeLng = 106.7350;

  /// Tile OpenStreetMap miễn phí của OpenFreeMap (không cần API key).
  static const mapStyle = 'https://tiles.openfreemap.org/styles/positron';
}
