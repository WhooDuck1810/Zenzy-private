import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/auth/data/auth_repository.dart';
import 'package:zenzy_frontend/features/auth/data/auth_session.dart';

const aUser = Me(id: 'u1', username: 'minh', displayName: 'Minh');
const anAuthResponse = AuthResponse(aUser, Tokens('access', 'refresh'));

/// Repository giả: ghi lại các lần gọi và trả dữ liệu dựng sẵn, không chạm tới mạng.
class FakeAuthRepository implements AuthRepository {
  /// Lỗi ném ra cho mọi lần gọi; null thì thành công.
  Object? failWith;

  /// Lỗi chỉ ném ra cho một thao tác (theo tên trong [calls]).
  final failOn = <String, Object>{};

  final calls = <String>[];
  SignupCodeSent signup = const SignupCodeSent('minh@example.com', 900, null);
  ResetCodeSent reset = const ResetCodeSent(600, null);

  void _record(String name, [String detail = '']) {
    calls.add(detail.isEmpty ? name : '$name:$detail');
    final e = failOn[name] ?? failWith;
    if (e != null) throw e;
  }

  @override
  Future<SignupCodeSent> register(String username, String password, String dob, String email) async {
    _record('register', '$username|$password|$dob|$email');
    return signup;
  }

  @override
  Future<AuthResponse> verifySignup(String email, String code) async {
    _record('verifySignup', '$email|$code');
    return anAuthResponse;
  }

  @override
  Future<SignupCodeSent> resendSignupCode(String email) async {
    _record('resendSignupCode', email);
    return signup;
  }

  @override
  Future<ResetCodeSent> forgotPassword(String login) async {
    _record('forgotPassword', login);
    return reset;
  }

  @override
  Future<void> resetPassword(String login, String code, String newPassword) async {
    _record('resetPassword', '$login|$code|$newPassword');
  }

  @override
  Future<AuthResponse> login(String username, String password) async {
    _record('login', '$username|$password');
    return anAuthResponse;
  }

  @override
  Future<AuthResponse> google(String idToken, {String? username, String? dob}) async {
    _record('google', '$idToken|$dob');
    return anAuthResponse;
  }

  @override
  Future<void> logout(String refreshToken) async => _record('logout');

  @override
  Future<Fetched<MeResponse>> me() async {
    _record('me');
    return const Fetched(MeResponse(aUser, Privacy(), {}));
  }

  @override
  Future<Me> updateProfile({String? displayName, String? bio, String? avatarUrl, bool clearAvatar = false, List<String>? interests}) async {
    _record('updateProfile', interests != null ? 'interests=${interests.join(',')}' : '$displayName');
    return Me(id: 'u1', username: 'minh', displayName: displayName ?? 'Minh', interests: interests ?? const []);
  }

  /// Tên đã có người dùng; các tên khác còn trống.
  final takenUsernames = <String>{};

  @override
  Future<UsernameCheck> usernameAvailable(String username) async {
    _record('usernameAvailable', username);
    return takenUsernames.contains(username) ? UsernameCheck(false, ['${username}01', '${username}02']) : const UsernameCheck(true, []);
  }

  @override
  Future<void> changePassword(String current, String next) async => _record('changePassword');

  @override
  Future<void> deleteAccount(String? password, String? idToken) async => _record('deleteAccount');

  @override
  Future<void> guardianConsent(bool confirmed) async => _record('guardianConsent', '$confirmed');
}

/// Phiên giả: ghi lại những gì ViewModel báo cho phiên.
class FakeAuthSession implements AuthSession {
  final authenticated = <AuthResponse>[];
  Me? me;
  int refreshed = 0;
  Object? failWith;

  @override
  Future<void> onAuthenticated(AuthResponse r) async {
    final e = failWith;
    if (e != null) throw e;
    authenticated.add(r);
  }

  @override
  void setMe(Me profile) => me = profile;

  @override
  Future<void> refreshMe() async => refreshed++;
}
