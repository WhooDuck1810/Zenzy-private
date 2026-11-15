import 'dart:async';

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

  /// Chờ người dùng ngừng gõ rồi mới hỏi server tên còn trống không.
  static const checkDelay = Duration(milliseconds: 450);

  Timer? _checkTimer;

  /// Kết quả kiểm tra tên đăng nhập: null khi chưa kiểm tra, đang chờ hoặc không hỏi được server (khi đó
  /// bước đăng ký vẫn kiểm tra lại và báo USERNAME_TAKEN nếu trùng).
  bool? usernameFree;

  /// Tên còn trống gần với tên đã gõ, chỉ có khi [usernameFree] là false.
  List<String> suggestions = const [];

  void setUsername(String v) {
    final next = v.trim().toLowerCase();
    if (next == username) return;
    _checkTimer?.cancel();
    change(() {
      username = next;
      usernameFree = null;
      suggestions = const [];
    });
    if (validUsername(next)) _checkTimer = Timer(checkDelay, () => _checkUsername(next));
  }

  Future<void> _checkUsername(String name) async {
    try {
      final r = await _repo.usernameAvailable(name);
      if (name != username || disposed) return; // người dùng đã gõ tiếp: bỏ kết quả cũ
      change(() {
        usernameFree = r.available;
        suggestions = r.available ? const [] : r.suggestions;
      });
    } catch (_) {
      // Không hỏi được (mất mạng, bị giới hạn tần suất): để bước đăng ký kiểm tra.
    }
  }

  /// Người dùng chọn một tên gợi ý.
  void pickSuggestion(String name) => setUsername(name);

  bool get usernameTaken => usernameFree == false;
  void setDisplayName(String v) => change(() => displayName = v);
  void setEmail(String v) => change(() => email = v.trim());
  void setPassword(String v) => change(() => password = v);
  void setDateOfBirth(String v) => change(() => dateOfBirth = v);

  // Chỉ báo lỗi một ô khi người dùng đã gõ gì đó vào ô ấy.
  bool get showUsernameError => username.isNotEmpty && !validUsername(username);
  bool get showEmailError => email.isNotEmpty && !validEmail(email);
  bool get showPasswordError => password.isNotEmpty && !validPassword(password);

  bool get canSubmit => !usernameTaken && validUsername(username) && validEmail(email) && validPassword(password) && dateOfBirth.isNotEmpty;

  /// Trả về thông tin mã đã gửi, hoặc null nếu form chưa hợp lệ hay server từ chối (xem [error]).
  Future<SignupCodeSent?> submit() async {
    if (!canSubmit) return null;
    SignupCodeSent? sent;
    await run(() async => sent = await _repo.register(username, password, dateOfBirth, email.trim().toLowerCase()));
    return sent;
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    super.dispose();
  }
}
