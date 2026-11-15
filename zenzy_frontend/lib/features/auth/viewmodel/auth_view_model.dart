import 'package:flutter/foundation.dart';

/// Phần chung của các ViewModel tài khoản: cờ đang chạy và lỗi của thao tác gần nhất.
abstract class AuthFormViewModel extends ChangeNotifier {
  bool busy = false;

  /// Lỗi của thao tác gần nhất, null nếu chưa có hoặc đã thành công.
  Object? error;

  bool _disposed = false;
  bool get disposed => _disposed;

  /// Đặt lỗi từ bên ngoài (ví dụ nút Google trên cùng màn hình), null để xoá.
  void showError(Object? e) {
    error = e;
    notify();
  }

  /// Sửa một trường nhập rồi báo cho màn hình vẽ lại.
  @protected
  void change(VoidCallback f) {
    f();
    notify();
  }

  /// Chạy một thao tác: bật [busy], xoá lỗi cũ, giữ lại lỗi nếu thất bại. Trả về true nếu thành công.
  @protected
  Future<bool> run(Future<void> Function() body) async {
    if (busy) return false;
    busy = true;
    error = null;
    notify();
    try {
      await body();
      return true;
    } catch (e) {
      error = e;
      return false;
    } finally {
      busy = false;
      notify();
    }
  }

  @protected
  void notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
