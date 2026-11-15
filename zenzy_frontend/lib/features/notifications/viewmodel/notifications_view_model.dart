import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models.dart';
import '../../../data/realtime.dart';
import '../data/notification_repository.dart';

/// Danh sách thông báo trong app (UC-22): tự làm mới khi có thông báo mới, đánh dấu đã đọc.
class NotificationsViewModel extends ChangeNotifier {
  NotificationsViewModel(this._repo, Stream<RtEvent> realtime, {required VoidCallback onAllRead}) : _onAllRead = onAllRead {
    _page = LoadVM<NotificationPage>(_repo.list)..addListener(notifyListeners);
    _sub = realtime.listen((e) {
      if (e is NewNotification) _page.reload(silent: true);
    });
  }

  final NotificationRepository _repo;

  /// Báo cho app biết không còn thông báo chưa đọc (xoá chấm đỏ trên chuông).
  final VoidCallback _onAllRead;
  late final LoadVM<NotificationPage> _page;
  StreamSubscription<RtEvent>? _sub;

  Ui<NotificationPage> get state => _page.state;
  List<AppNotification> get items => _page.value?.items ?? const [];

  /// Dữ liệu đang hiện lấy từ bộ nhớ đệm vì mất mạng (NFR-05).
  bool get offline => switch (_page.state) { Ready<NotificationPage>(:final offline) => offline, _ => false };

  Future<void> reload() => _page.reload();
  Future<void> refresh() => _page.reload(silent: true);

  /// Đánh dấu một thông báo đã đọc và trả về dữ liệu để mở đúng màn hình nó trỏ tới (UC-22 bước 3).
  Map<String, String> open(AppNotification n) {
    // Đánh dấu trên server là phụ: lỗi thì lần tải sau vẫn hiện là chưa đọc.
    _repo.read(n.id).catchError((_) {});
    _page.update((p) => p.withItems([for (final x in p.items) x.id == n.id ? x.markRead() : x]));
    final data = <String, String>{'type': n.type};
    for (final k in const ['event_id', 'conversation_id', 'user_id', 'shop_id']) {
      final v = n.field(k);
      if (v != null) data[k] = v;
    }
    // Yêu cầu tham gia mở sự kiện, không mở hồ sơ người xin.
    if (n.type == 'EVENT_JOIN_REQUEST') data.remove('user_id');
    return data;
  }

  /// Đánh dấu tất cả đã đọc. Lỗi thì bỏ qua: danh sách giữ nguyên.
  Future<bool> markAllRead() async {
    try {
      await _repo.readAll();
      _onAllRead();
      _page.reload(silent: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _page.dispose();
    super.dispose();
  }
}
