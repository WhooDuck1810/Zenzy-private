import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Lưu cặp token (mã hoá bằng Android Keystore qua flutter_secure_storage, NFR-07) và id người dùng
/// sở hữu chúng (dùng để tách bộ nhớ đệm offline giữa các tài khoản).
class TokenStore {
  final _storage = const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  String? access;
  String? refresh;
  String? userId;

  bool get loggedIn => refresh != null;

  Future<void> load() async {
    try {
      access = await _storage.read(key: 'access');
      refresh = await _storage.read(key: 'refresh');
      userId = await _storage.read(key: 'user_id');
    } catch (_) {
      // Khoá bị đặt lại (ví dụ khôi phục dữ liệu sang máy mới): đăng nhập lại.
      await clear();
    }
  }

  Future<void> save(String access, String refresh, [String? userId]) async {
    this.access = access;
    this.refresh = refresh;
    if (userId != null) this.userId = userId;
    try {
      await _storage.write(key: 'access', value: access);
      await _storage.write(key: 'refresh', value: refresh);
      if (userId != null) await _storage.write(key: 'user_id', value: userId);
    } catch (_) {}
  }

  Future<void> clear() async {
    access = null;
    refresh = null;
    userId = null;
    try {
      await _storage.deleteAll();
    } catch (_) {}
  }
}
