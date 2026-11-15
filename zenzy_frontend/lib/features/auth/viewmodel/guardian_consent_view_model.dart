import '../data/auth_repository.dart';
import '../data/auth_session.dart';
import 'auth_view_model.dart';

/// NFR-20: phụ huynh / người giám hộ đồng ý trước khi người dưới 16 tuổi bật chia sẻ vị trí.
class GuardianConsentViewModel extends AuthFormViewModel {
  GuardianConsentViewModel(this._repo, this._session);
  final AuthRepository _repo;
  final AuthSession _session;

  bool confirmed = false;

  void setConfirmed(bool v) => change(() => confirmed = v);
  void toggle() => setConfirmed(!confirmed);

  /// Ghi nhận sự đồng ý rồi tải lại hồ sơ để app biết đã được phép chia sẻ vị trí.
  Future<bool> submit() async {
    if (!confirmed) return false;
    return run(() async {
      await _repo.guardianConsent(true);
      await _session.refreshMe();
    });
  }
}
