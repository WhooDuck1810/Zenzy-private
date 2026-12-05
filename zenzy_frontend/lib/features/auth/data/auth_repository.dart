import '../../../data/api.dart';
import '../../../data/models.dart';

/// Kết quả hỏi server một tên đăng nhập còn trống không.
class UsernameCheck {
  const UsernameCheck(this.available, this.suggestions);
  final bool available;
  final List<String> suggestions;
}

/// Repository của miền Tài khoản (spec 4.5, COMP-01): đăng ký, đăng nhập, quên mật khẩu và hồ sơ của
/// chính người dùng. Bọc REST API; không biết gì về giao diện.
class AuthRepository {
  AuthRepository(this._api);
  final Api _api;

  /// Đăng ký bước 1: server gửi mã 6 số tới [email]; tài khoản chỉ được tạo ở [verifySignup].
  Future<SignupCodeSent> register(String username, String password, String dob, String email) async =>
      SignupCodeSent.fromJson(await _api.send('POST', 'auth/register', json: {
        'username': username,
        'password': password,
        'date_of_birth': dob,
        'email': email,
      }));

  /// Tên đăng nhập này còn trống không? Nếu đã có người dùng, kèm vài tên gợi ý còn trống.
  Future<UsernameCheck> usernameAvailable(String username) async {
    final j = await _api.get('auth/username-available', {'username': username});
    return UsernameCheck(j['available'] == true, [for (final s in (j['suggestions'] as List? ?? const [])) '$s']);
  }

  /// Đăng ký bước 2: mã trong email tạo tài khoản và đăng nhập luôn.
  Future<AuthResponse> verifySignup(String email, String code) async =>
      AuthResponse.fromJson(await _api.send('POST', 'auth/register/verify', json: {'email': email, 'code': code}));

  /// Gửi lại mã xác minh cho lần đăng ký đang chờ.
  Future<SignupCodeSent> resendSignupCode(String email) async =>
      SignupCodeSent.fromJson(await _api.send('POST', 'auth/register/resend', json: {'email': email}));

  /// Quên mật khẩu bước 1: server gửi mã 6 số về email của tài khoản.
  Future<ResetCodeSent> forgotPassword(String login) async =>
      ResetCodeSent.fromJson(await _api.send('POST', 'auth/password/forgot', json: {'login': login}));

  /// Quên mật khẩu bước 2: mã + mật khẩu mới, không cần mật khẩu cũ.
  Future<void> resetPassword(String login, String code, String newPassword) =>
      _api.call('POST', 'auth/password/reset', json: {'login': login, 'code': code, 'new_password': newPassword});

  Future<AuthResponse> login(String username, String password) async =>
      AuthResponse.fromJson(await _api.send('POST', 'auth/login', json: {'username': username, 'password': password}));

  Future<AuthResponse> google(String idToken, {String? username, String? dob}) async => AuthResponse.fromJson(
      await _api.send('POST', 'auth/google', json: {
        'id_token': idToken,
        if (username != null) 'username': username,
        if (dob != null) 'date_of_birth': dob,
      }));

  Future<void> logout(String refreshToken) async {
    try {
      await _api.call('POST', 'auth/logout', json: {'refresh_token': refreshToken});
    } catch (_) {}
  }

  Future<Fetched<MeResponse>> me() => _api.getCached('me', 'me', MeResponse.fromJson);

  /// Email không có ở đây: nó bị khoá sau khi đăng ký (nhận mã quên mật khẩu), server từ chối đổi.
  Future<Me> updateProfile({String? displayName, String? bio, String? avatarUrl, bool clearAvatar = false, List<String>? interests}) async {
    final body = <String, dynamic>{
      'interests': ?interests,
      if (displayName != null) 'display_name': displayName,
      if (bio != null) 'bio': bio,
      if (clearAvatar) 'avatar_url': null else if (avatarUrl != null) 'avatar_url': avatarUrl,
    };
    return Me.fromJson(await _api.send('PATCH', 'me', json: body));
  }

  /// Gửi kèm refresh token của phiên này để server giữ lại nó và đăng xuất mọi phiên khác.
  Future<void> changePassword(String current, String next) => _api.call('PUT', 'me/password', json: {
        'current_password': current,
        'new_password': next,
        if (_api.tokens.refresh != null) 'refresh_token': _api.tokens.refresh,
      });

  /// Chỉ gửi trường có giá trị: server không nhận null cho trường xác nhận không dùng tới.
  Future<void> deleteAccount(String? password, String? idToken) => _api.call('DELETE', 'me', json: {
        if (password != null) 'password': password,
        if (idToken != null) 'id_token': idToken,
      });

  Future<void> guardianConsent(bool confirmed) => _api.call('PUT', 'me/guardian-consent', json: {'confirmed': confirmed});
}
