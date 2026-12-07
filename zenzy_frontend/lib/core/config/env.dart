import 'package:flutter/foundation.dart';

/// Số phiên bản hiện trong Cài đặt; test giữ nó khớp với `pubspec.yaml`.
const appVersion = '1.12.0';

/// Cấu hình phía client, đổi khi build bằng `--dart-define`:
///
/// ```bash
/// flutter run --dart-define=API_BASE_URL=https://zenzy.dpdns.org/v1
/// ```
class Env {
  static const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Địa chỉ REST API (server theo spec, prefix `/v1`). Mặc định trên Android: server chạy trên máy
  /// tính, nhìn từ emulator (10.0.2.2 = máy tính), cổng 3100 như `zenzy_backend/.env.example`.
  /// Mặc định trên web: cùng địa chỉ đang phục vụ trang (Caddy chuyển `/v1` cho API), nên bản web
  /// không cần CORS và không phải build lại khi đổi tên miền.
  static final String apiBaseUrl = _apiBaseUrl.isNotEmpty
      ? _apiBaseUrl
      : kIsWeb
          ? '${Uri.base.origin}/v1'
          : 'http://10.0.2.2:3100/v1';

  /// Web OAuth client ID cho đăng nhập Google. Để trống = nút Google báo chưa cấu hình (giống app Kotlin).
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  /// Firebase Cloud Messaging (thông báo đẩy khi app đã tắt, UC-22). Lấy trong Firebase console → Project
  /// settings → app Android. Để trống = không dùng FCM; app vẫn tự hiện thông báo khi còn chạy.
  ///
  /// ```bash
  /// flutter build apk --dart-define=FCM_PROJECT_ID=... --dart-define=FCM_APP_ID=1:...:android:...
  ///   --dart-define=FCM_API_KEY=... --dart-define=FCM_SENDER_ID=...
  /// ```
  static const fcmProjectId = String.fromEnvironment('FCM_PROJECT_ID');
  static const fcmAppId = String.fromEnvironment('FCM_APP_ID');
  static const fcmApiKey = String.fromEnvironment('FCM_API_KEY');
  static const fcmSenderId = String.fromEnvironment('FCM_SENDER_ID');
  static bool get fcmConfigured => fcmProjectId != '' && fcmAppId != '' && fcmApiKey != '' && fcmSenderId != '';

  /// Thảo Điền, TP.HCM: tâm bản đồ khi chưa biết vị trí thiết bị.
  static const homeLat = 10.8035;
  static const homeLng = 106.7350;

  /// Kiểu bản đồ riêng của Zenzy (Positron của OpenFreeMap tô lại màu). Tile OpenStreetMap vẫn lấy miễn phí từ
  /// OpenFreeMap, không cần API key.
  static const mapStyle = 'assets/map/zenzy_style.json';
}
