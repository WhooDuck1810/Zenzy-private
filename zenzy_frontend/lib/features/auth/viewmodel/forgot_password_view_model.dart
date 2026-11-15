import '../../../core/utils/validators.dart';
import '../../../data/models.dart';
import '../data/auth_repository.dart';
import 'auth_view_model.dart';

/// Quên mật khẩu: bước 1 nhập username/email để nhận mã 6 số qua email, bước 2 nhập mã và mật khẩu mới
/// (không cần mật khẩu cũ).
class ForgotPasswordViewModel extends AuthFormViewModel {
  ForgotPasswordViewModel(this._repo);
  final AuthRepository _repo;

  String login = '';
  String code = '';
  String password = '';
  String confirm = '';

  /// Khác null khi đã gửi mã, tức đang ở bước 2.
  ResetCodeSent? sent;

  void setLogin(String v) => change(() => login = v.trim());
  void setCode(String v) => change(() => code = digitsOnly(v));
  void setPassword(String v) => change(() => password = v);
  void setConfirm(String v) => change(() => confirm = v);

  bool get canSendCode => login.isNotEmpty;
  bool get showPasswordError => password.isNotEmpty && !validPassword(password);
  bool get showConfirmError => confirm.isNotEmpty && confirm != password;
  bool get canReset => code.length == 6 && validPassword(password) && confirm == password;

  String get _login => login.trim().toLowerCase();

  /// Bước 1 (và "gửi lại mã" ở bước 2).
  Future<bool> sendCode() => run(() async {
        final r = await _repo.forgotPassword(_login);
        sent = r;
        code = r.devCode ?? '';
      });

  /// Bước 2: đổi mật khẩu; thành công thì người dùng đăng nhập lại bằng mật khẩu mới.
  Future<bool> reset() async {
    if (!canReset) return false;
    return run(() => _repo.resetPassword(_login, code, password));
  }
}
