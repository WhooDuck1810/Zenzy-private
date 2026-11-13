import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../core/config/env.dart';

/// Đăng nhập Google (google_sign_in 7, Credential Manager trên Android).
///
/// Cần [Env.googleWebClientId] (Web OAuth client ID) để Google phát ID token có audience là client đó;
/// server kiểm tra token với `GOOGLE_CLIENT_IDS`. Trống = chưa cấu hình, nút Google báo lý do.
class GoogleAuth {
  GoogleAuth._();
  static final instance = GoogleAuth._();

  static bool get configured => Env.googleWebClientId.isNotEmpty;

  Future<void>? _init;

  // Android: serverClientId (Credential Manager). Web: clientId của chính trang (Google Identity Services).
  Future<void> _ensureInit() => _init ??= kIsWeb
      ? GoogleSignIn.instance.initialize(clientId: Env.googleWebClientId)
      : GoogleSignIn.instance.initialize(serverClientId: Env.googleWebClientId);

  /// Bản web không gọi được [signIn] (trình duyệt bắt buộc người dùng bấm nút do Google vẽ, xem
  /// `googleWebButton`). Kết quả đăng nhập từ nút đó đến qua stream này.
  Stream<GoogleIdentity> webSignIns() async* {
    if (!configured) return;
    await _ensureInit();
    await for (final e in GoogleSignIn.instance.authenticationEvents) {
      if (e is! GoogleSignInAuthenticationEventSignIn) continue;
      final idToken = e.user.authentication.idToken;
      if (idToken == null) continue;
      yield GoogleIdentity(idToken, e.user.displayName ?? e.user.email.split('@').first, e.user.email);
    }
  }

  /// Chuẩn bị nút Google trên web (phải khởi tạo xong mới vẽ được nút).
  Future<void> prepareWeb() => configured ? _ensureInit() : Future.value();


  /// Mở hộp thoại chọn tài khoản Google và trả về ID token + tên gợi ý.
  /// Trả về null nếu người dùng huỷ. Ném [GoogleAuthException] khi chưa cấu hình hoặc Google lỗi.
  Future<GoogleIdentity?> signIn() async {
    if (!configured) throw GoogleAuthException.notConfigured();
    if (kIsWeb) throw GoogleAuthException('Use the Google button on the sign-in screen.');
    await _ensureInit();
    try {
      final account = await GoogleSignIn.instance.authenticate(scopeHint: const ['email']);
      final idToken = account.authentication.idToken;
      if (idToken == null) throw GoogleAuthException('Google did not return an ID token.');
      return GoogleIdentity(idToken, account.displayName ?? account.email.split('@').first, account.email);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) return null;
      throw GoogleAuthException('Google sign-in failed (${e.code.name}). ${e.description ?? ''}'.trim());
    }
  }

  /// Quên tài khoản đã chọn để lần sau hiện lại hộp chọn tài khoản (gọi khi đăng xuất).
  Future<void> signOut() async {
    if (!configured) return;
    try {
      await _ensureInit();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}

class GoogleIdentity {
  const GoogleIdentity(this.idToken, this.suggestedName, this.email);
  final String idToken;
  final String suggestedName;
  final String email;
}

class GoogleAuthException implements Exception {
  GoogleAuthException(this.message) : notConfigured = false;
  GoogleAuthException.notConfigured()
      : message = 'Google sign-in is not configured for this build yet.',
        notConfigured = true;
  final String message;
  final bool notConfigured;
  @override
  String toString() => message;
}
