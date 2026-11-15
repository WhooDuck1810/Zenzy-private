import 'package:flutter/foundation.dart';

import '../../../data/models.dart';

/// Cài đặt quyền riêng tư vị trí đang có hiệu lực, dùng chung cho cả app (bản đồ, chỉ báo Ghost Mode,
/// việc gửi vị trí). Hiện thực thật là `Zenzy` (`lib/data/session.dart`).
abstract interface class PrivacyStore {
  ValueListenable<Privacy> get privacy;

  /// Ghi cài đặt mới server vừa trả về; việc chia sẻ vị trí đổi theo ngay.
  void setPrivacy(Privacy p);
}
