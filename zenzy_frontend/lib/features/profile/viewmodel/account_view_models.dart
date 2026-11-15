import 'package:flutter/foundation.dart';

import '../../../core/utils/validators.dart';
import '../../../data/models.dart';
import '../../auth/data/auth_repository.dart';
import '../data/account_session.dart';

/// UC-02: sửa tên hiển thị, ảnh đại diện, giới thiệu và email.
class EditProfileViewModel extends ChangeNotifier {
  EditProfileViewModel(this._repo, this._session) {
    _seed();
    _session.me.addListener(_onMe);
  }

  static const maxBio = 200;

  final AuthRepository _repo;
  final AccountSession _session;

  String name = '';
  String bio = '';
  String email = '';
  String? avatarUrl;
  bool busy = false;
  bool uploading = false;

  /// Lỗi của lần lưu gần nhất, null nếu thành công.
  Object? error;

  bool _seeded = false;
  bool _disposed = false;

  Me? get me => _session.me.value;

  // Mở màn này lúc hồ sơ chưa tải xong (mở lạnh): điền các ô khi hồ sơ về, nếu người dùng chưa gõ gì.
  void _seed() {
    final m = me;
    if (_seeded || m == null) return;
    _seeded = true;
    if (name.isEmpty) name = m.displayName;
    if (bio.isEmpty) bio = m.bio;
    if (email.isEmpty) email = m.email ?? '';
    avatarUrl ??= m.avatarUrl;
  }

  void _onMe() {
    _seed();
    _notify();
  }

  void setName(String v) => _change(() => name = v);
  void setBio(String v) => _change(() => bio = v);
  void setEmail(String v) => _change(() => email = v.trim());
  void removeAvatar() => _change(() => avatarUrl = null);

  // Ảnh do màn hình chọn và tải lên; ViewModel chỉ giữ trạng thái và kết quả.
  void startUpload() => _change(() => uploading = true);

  /// [url] là null khi người dùng huỷ hoặc tải lỗi: giữ ảnh cũ.
  void finishUpload(String? url) => _change(() {
        uploading = false;
        if (url != null) avatarUrl = url;
      });

  bool get showEmailError => email.isNotEmpty && !validEmail(email);

  bool get canSave => (name.trim().isNotEmpty || me != null) && !uploading && !busy && (email.isEmpty || validEmail(email));

  String get _newEmail => email.trim().toLowerCase();

  /// Email là nơi nhận mã quên mật khẩu, nên đổi email phải xác nhận lại danh tính.
  bool get emailChanged => _newEmail != (me?.email ?? '');

  /// Tài khoản chỉ dùng Google không có mật khẩu: xác nhận bằng cách đăng nhập Google lại.
  bool get reauthWithGoogle => me?.hasPassword == false;

  /// Hồ sơ như sẽ hiện sau khi lưu (cho ảnh xem trước).
  PublicUser? get preview {
    final m = me;
    if (m == null) return null;
    return m.asPublic().copyWith(displayName: name.trim().isEmpty ? m.displayName : name, avatarUrl: avatarUrl, clearAvatar: avatarUrl == null);
  }

  /// Lưu hồ sơ. Khi [emailChanged], truyền [password] hoặc [idToken] đã xác nhận lại.
  Future<bool> save({String? password, String? idToken}) async {
    if (!canSave) return false;
    busy = true;
    error = null;
    _notify();
    try {
      final saved = await _repo.updateProfile(
        displayName: name.trim().isEmpty ? null : name.trim(),
        bio: bio.trim(),
        avatarUrl: avatarUrl,
        clearAvatar: avatarUrl == null,
        email: _newEmail,
        currentPassword: password,
        idToken: idToken,
      );
      _session.setMe(saved);
      await _session.refreshMe();
      return true;
    } catch (e) {
      error = e;
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _change(VoidCallback f) {
    f();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session.me.removeListener(_onMe);
    super.dispose();
  }
}

/// Cài đặt tài khoản: đăng xuất và xoá tài khoản.
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel(this._repo, this._session, {required Future<void> Function() googleSignOut}) : _googleSignOut = googleSignOut {
    _session.me.addListener(notifyListeners);
  }

  final AuthRepository _repo;
  final AccountSession _session;

  /// Quên tài khoản Google đã chọn trên máy.
  final Future<void> Function() _googleSignOut;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  Me? get me => _session.me.value;

  /// Tài khoản chỉ dùng Google không có mật khẩu để đổi.
  bool get canChangePassword => me?.hasPassword != false;

  /// Xoá tài khoản cần xác nhận bằng mật khẩu, hoặc bằng cách đăng nhập Google lại.
  bool get reauthWithGoogle => me?.hasPassword == false;

  Future<void> logout() => _session.logout();

  /// Xoá vĩnh viễn tài khoản rồi kết thúc phiên. Truyền [password] hoặc [idToken] đã xác nhận lại.
  Future<bool> deleteAccount({String? password, String? idToken}) async {
    error = null;
    try {
      await _repo.deleteAccount(password == null || password.isEmpty ? null : password, idToken);
      await _googleSignOut();
      await _session.endSession();
      return true;
    } catch (e) {
      error = e;
      return false;
    }
  }

  @override
  void dispose() {
    _session.me.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Đổi mật khẩu. Server đăng xuất mọi máy khác và giữ phiên hiện tại.
class ChangePasswordViewModel extends ChangeNotifier {
  ChangePasswordViewModel(this._repo);
  final AuthRepository _repo;

  String current = '';
  String next = '';
  bool busy = false;

  /// Lỗi của lần đổi gần nhất, null nếu chưa có.
  Object? error;

  bool _disposed = false;

  bool get showNextError => next.isNotEmpty && !validPassword(next);
  bool get canSubmit => current.isNotEmpty && validPassword(next) && !busy;

  void setCurrent(String v) {
    current = v;
    _notify();
  }

  void setNext(String v) {
    next = v;
    _notify();
  }

  Future<bool> submit() async {
    if (!canSubmit) return false;
    busy = true;
    error = null;
    _notify();
    try {
      await _repo.changePassword(current, next);
      return true;
    } catch (e) {
      error = e;
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
