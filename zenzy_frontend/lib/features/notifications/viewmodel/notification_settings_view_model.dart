import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart' show online;
import '../data/notification_repository.dart';

/// Các loại thông báo bật/tắt được, theo thứ tự hiện trên màn cài đặt.
const notificationTypes = [
  'FRIEND_REQUEST',
  'FRIEND_ACCEPTED',
  'EVENT_JOIN_REQUEST',
  'EVENT_REQUEST_RESULT',
  'EVENT_UPDATE',
  'CHAT_MESSAGE',
  'SHOP_REVIEW',
  'MODERATION',
  'ACCOUNT',
];

/// Bật/tắt thông báo đẩy theo từng loại (UC-22). Danh sách trong app vẫn cập nhật dù tắt.
class NotificationSettingsViewModel extends ChangeNotifier {
  NotificationSettingsViewModel(this._repo) {
    _settings = LoadVM<Map<String, bool>>(() async => online(await _repo.settings()))..addListener(notifyListeners);
  }

  final NotificationRepository _repo;
  late final LoadVM<Map<String, bool>> _settings;

  /// Lỗi của lần đổi gần nhất, null nếu thành công.
  Object? error;

  Ui<Map<String, bool>> get state => _settings.state;

  /// Loại chưa có cài đặt thì coi như đang bật.
  bool isOn(String type) => _settings.value?[type] != false;

  Future<void> reload() => _settings.reload();

  /// Đổi ngay trên màn hình rồi mới gọi server; server từ chối thì tải lại cài đặt thật.
  Future<bool> setOn(String type, bool on) async {
    error = null;
    _settings.update((m) => {...m, type: on});
    try {
      await _repo.setSetting(type, on);
      return true;
    } catch (e) {
      error = e;
      _settings.reload(silent: true);
      return false;
    }
  }

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }
}
