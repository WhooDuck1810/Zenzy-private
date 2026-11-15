import '../../../data/api.dart';
import '../../../data/google_auth.dart';
import '../data/auth_repository.dart';
import '../data/auth_session.dart';
import 'auth_view_model.dart';

enum GoogleSignInOutcome {
  success,
  cancelled,
  failed,

  /// Lần đầu đăng nhập Google: còn thiếu ngày sinh, xem [GoogleSignInViewModel.pending].
  profileRequired,
}

/// "Continue with Google" (UC-01): gửi ID token lên server; lần đầu server trả `PROFILE_REQUIRED` thì
/// chuyển sang màn hoàn tất hồ sơ.
class GoogleSignInViewModel extends AuthFormViewModel {
  GoogleSignInViewModel(this._repo, this._session);
  final AuthRepository _repo;
  final AuthSession _session;

  /// Tài khoản Google đang chờ hoàn tất hồ sơ.
  GoogleIdentity? pending;

  /// [identity] mở hộp chọn tài khoản Google (hoặc trả kết quả từ nút Google trên web); null là người dùng huỷ.
  Future<GoogleSignInOutcome> signIn(Future<GoogleIdentity?> Function() identity) async {
    var outcome = GoogleSignInOutcome.failed;
    await run(() async {
      final g = await identity();
      if (g == null) {
        outcome = GoogleSignInOutcome.cancelled;
        return;
      }
      try {
        await _session.onAuthenticated(await _repo.google(g.idToken));
        outcome = GoogleSignInOutcome.success;
      } on ApiException catch (e) {
        if (e.code != 'PROFILE_REQUIRED') rethrow;
        pending = g;
        outcome = GoogleSignInOutcome.profileRequired;
      }
    });
    return outcome;
  }
}

/// UC-01 bước 4: lần đầu đăng nhập Google chỉ hỏi ngày sinh; server tự đặt username và tên hiển thị
/// theo tài khoản Google.
class GoogleProfileViewModel extends AuthFormViewModel {
  GoogleProfileViewModel(this._repo, this._session, this._idToken);
  final AuthRepository _repo;
  final AuthSession _session;
  final String _idToken;

  /// Ngày sinh dạng "YYYY-MM-DD"; trống khi chưa chọn.
  String dateOfBirth = '';

  bool get canSubmit => dateOfBirth.isNotEmpty;

  void setDateOfBirth(String v) => change(() => dateOfBirth = v);

  Future<bool> submit() async {
    if (!canSubmit) return false;
    return run(() async => _session.onAuthenticated(await _repo.google(_idToken, dob: dateOfBirth)));
  }
}
