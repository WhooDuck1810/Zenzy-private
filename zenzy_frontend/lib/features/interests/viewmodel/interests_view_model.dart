import 'package:flutter/foundation.dart';

import '../../auth/data/auth_repository.dart';
import '../../profile/data/account_session.dart';
import '../interests.dart';

/// Chọn sở thích (bước sau khi đăng ký và trong Hồ sơ). Bản đồ dùng chúng để chỉ hiện sự kiện và
/// cửa hàng hợp với người dùng ("Theo sở thích của tôi").
class InterestsViewModel extends ChangeNotifier {
  InterestsViewModel(this._repo, this._session) : selected = {...?_session.me.value?.interests.where(interestIds.contains)};

  final AuthRepository _repo;
  final AccountSession _session;

  final Set<String> selected;
  bool busy = false;
  Object? error;
  bool _disposed = false;

  bool isSelected(String id) => selected.contains(id);

  void toggle(String id) {
    if (!interestIds.contains(id)) return;
    if (!selected.remove(id)) selected.add(id);
    _notify();
  }

  /// Lưu lựa chọn lên server (thay toàn bộ danh sách cũ). True nếu thành công.
  Future<bool> save() async {
    if (busy) return false;
    busy = true;
    error = null;
    _notify();
    try {
      // Giữ thứ tự của danh sách gốc để server và app hiện cùng một thứ tự.
      final ordered = [for (final id in interestIds) if (selected.contains(id)) id];
      _session.setMe(await _repo.updateProfile(interests: ordered));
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
