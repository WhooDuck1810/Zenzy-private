import '../../../data/api.dart';
import '../data/auth_repository.dart';
import '../data/auth_session.dart';
import 'auth_view_model.dart';

enum LoginOutcome {
  success,
  failed,

  /// Sai 20 lần: tài khoản chỉ mở khoá bằng cách đặt lại mật khẩu.
  passwordResetRequired,
}

/// Đăng nhập bằng username + mật khẩu (UC-01).
class LoginViewModel extends AuthFormViewModel {
  LoginViewModel(this._repo, this._session);
  final AuthRepository _repo;
  final AuthSession _session;

  String username = '';
  String password = '';

  bool get canSubmit => username.isNotEmpty && password.isNotEmpty;

  void setUsername(String v) => change(() => username = v.trim());
  void setPassword(String v) => change(() => password = v);

  Future<LoginOutcome> submit() async {
    final ok = await run(() async => _session.onAuthenticated(await _repo.login(username.toLowerCase(), password)));
    if (ok) return LoginOutcome.success;
    final e = error;
    return e is ApiException && e.code == 'PASSWORD_RESET_REQUIRED' ? LoginOutcome.passwordResetRequired : LoginOutcome.failed;
  }
}
