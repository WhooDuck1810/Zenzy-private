import '../../../core/utils/validators.dart';
import '../../../data/models.dart';
import '../data/auth_repository.dart';
import 'auth_view_model.dart';

/// Đăng ký bước 1 (UC-01): kiểm tra form rồi xin server gửi mã 6 số tới email. Tài khoản chỉ được tạo
/// khi nhập đúng mã ở bước 2.
class RegisterViewModel extends AuthFormViewModel {
  RegisterViewModel(this._repo);
  final AuthRepository _repo;

  String username = '';
  String displayName = '';
  String email = '';
  String password = '';

  /// Ngày sinh dạng "YYYY-MM-DD"; trống khi chưa chọn.
  String dateOfBirth = '';

  void setUsername(String v) => change(() => username = v.trim().toLowerCase());
  void setDisplayName(String v) => change(() => displayName = v);
  void setEmail(String v) => change(() => email = v.trim());
  void setPassword(String v) => change(() => password = v);
  void setDateOfBirth(String v) => change(() => dateOfBirth = v);

  // Chỉ báo lỗi một ô khi người dùng đã gõ gì đó vào ô ấy.
  bool get showUsernameError => username.isNotEmpty && !validUsername(username);
  bool get showEmailError => email.isNotEmpty && !validEmail(email);
  bool get showPasswordError => password.isNotEmpty && !validPassword(password);

  bool get canSubmit => validUsername(username) && validEmail(email) && validPassword(password) && dateOfBirth.isNotEmpty;

  /// Trả về thông tin mã đã gửi, hoặc null nếu form chưa hợp lệ hay server từ chối (xem [error]).
  Future<SignupCodeSent?> submit() async {
    if (!canSubmit) return null;
    SignupCodeSent? sent;
    await run(() async => sent = await _repo.register(username, password, dateOfBirth, email.trim().toLowerCase()));
    return sent;
  }
}
