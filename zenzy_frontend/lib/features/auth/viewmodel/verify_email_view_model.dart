import 'dart:async';

import '../../../core/utils/validators.dart';
import '../../../data/api.dart';
import '../../../data/models.dart';
import '../data/auth_repository.dart';
import '../data/auth_session.dart';
import 'auth_view_model.dart';

enum VerifyOutcome {
  success,
  failed,

  /// Sai mã quá 5 lần: lần đăng ký bị huỷ, phải đăng ký lại.
  signupExpired,
}

/// Đăng ký bước 2: nhập mã 6 số trong email để tạo tài khoản. Gửi lại mã được sau [resendDelay] giây.
class VerifyEmailViewModel extends AuthFormViewModel {
  VerifyEmailViewModel(this._repo, this._session, {required SignupCodeSent sent, required String displayName})
      : sent = sent,
        _displayName = displayName.trim(),
        code = sent.devCode ?? '' {
    _startCooldown();
  }

  static const resendDelay = 60;

  final AuthRepository _repo;
  final AuthSession _session;
  final String _displayName;

  SignupCodeSent sent;

  /// Mã đang nhập. Server không có SMTP (chạy local) thì trả sẵn mã để thử.
  String code;

  /// Số giây còn phải chờ trước khi gửi lại mã.
  int cooldown = resendDelay;
  Timer? _timer;

  bool get canSubmit => code.length == 6;
  bool get canResend => cooldown <= 0 && !busy;

  void setCode(String v) => change(() => code = digitsOnly(v));

  void _startCooldown() {
    _timer?.cancel();
    cooldown = resendDelay;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      cooldown--;
      if (cooldown <= 0) t.cancel();
      notify();
    });
  }

  Future<VerifyOutcome> verify() async {
    final ok = await run(() async {
      await _session.onAuthenticated(await _repo.verifySignup(sent.email, code));
      if (_displayName.isNotEmpty) {
        // Tên hiển thị là tuỳ chọn: tài khoản đã tạo xong, lỗi ở đây không chặn việc vào app.
        try {
          _session.setMe(await _repo.updateProfile(displayName: _displayName));
        } catch (_) {}
      }
    });
    if (ok) return VerifyOutcome.success;
    final e = error;
    return e is ApiException && e.code == 'SIGNUP_EXPIRED' ? VerifyOutcome.signupExpired : VerifyOutcome.failed;
  }

  /// Xin mã mới. Trả về true nếu server đã gửi.
  Future<bool> resend() async {
    if (!canResend) return false;
    error = null;
    notify();
    try {
      sent = await _repo.resendSignupCode(sent.email);
      if (disposed) return true;
      code = sent.devCode ?? '';
      _startCooldown();
      notify();
      return true;
    } catch (e) {
      error = e;
      notify();
      return false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
