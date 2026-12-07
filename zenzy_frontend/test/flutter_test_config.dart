import 'dart:async';

import 'package:zenzy_frontend/ui/i18n.dart';

/// App mặc định tiếng Việt; test so với câu tiếng Anh (khoá dịch) nên chạy ở chế độ tiếng Anh.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  I18n.instance.vietnamese = false;
  await testMain();
}
