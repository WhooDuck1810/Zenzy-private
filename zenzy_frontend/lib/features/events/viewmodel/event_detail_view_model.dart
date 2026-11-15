import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart' show online;
import '../../../data/models.dart';
import '../../../data/realtime.dart';
import '../data/event_repository.dart';

/// Trạng thái màn chi tiết sự kiện (UC-08) và các thao tác tham gia / huỷ / rời (UC-09, UC-10, UC-11).
class EventDetailViewModel extends ChangeNotifier {
  EventDetailViewModel(this._repo, Stream<RtEvent> realtime, this.eventId) {
    event = LoadVM<Event>(() async => online(await _repo.detail(eventId)))..addListener(notifyListeners);
    participants = LoadVM<List<Participant>>(() async => online(await _repo.participants(eventId)))..addListener(notifyListeners);
    _joinKey = _repo.newKey();
    // Server báo sự kiện đổi (có người tham gia, bị huỷ...): tải lại ngầm.
    _sub = realtime.listen((e) {
      if (e is EventChanged && e.eventId == eventId) _refresh();
    });
  }

  final EventRepository _repo;
  final String eventId;
  late final LoadVM<Event> event;
  late final LoadVM<List<Participant>> participants;
  StreamSubscription<RtEvent>? _sub;
  late String _joinKey;
  bool _disposed = false;

  /// Đang chạy một thao tác (nút hiện vòng xoay, không nhận thêm thao tác).
  bool busy = false;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  Ui<Event> get state => event.state;

  List<Participant> get approved => [
        for (final p in participants.value ?? const <Participant>[])
          if (p.status == 'APPROVED') p,
      ];

  int get pendingCount => (participants.value ?? const <Participant>[]).where((p) => p.status == 'PENDING').length;

  static bool isHost(Event e) => e.myStatus == 'HOST';

  /// Sự kiện còn diễn ra (chưa kết thúc, chưa bị huỷ hay ẩn).
  static bool isActive(Event e) => e.status == 'OPEN' || e.status == 'FULL';

  Future<void> reload() async {
    await Future.wait([event.reload(), participants.reload()]);
  }

  void _refresh() {
    event.reload(silent: true);
    participants.reload(silent: true);
  }

  /// Xin tham gia. Key giữ nguyên khi thử lại, đổi sau khi thành công (NFR-06).
  Future<bool> join() => _act(() async {
        await _repo.join(eventId, _joinKey);
        _joinKey = _repo.newKey();
      });

  /// Huỷ yêu cầu đang chờ, hoặc rời sự kiện đã được duyệt.
  Future<bool> withdraw() => _act(() => _repo.withdraw(eventId));

  /// Người tổ chức huỷ sự kiện; lý do trống thì không gửi.
  Future<bool> cancel(String reason) {
    final r = reason.trim();
    return _act(() => _repo.cancel(eventId, r.isEmpty ? null : r));
  }

  Future<bool> _act(Future<void> Function() block) async {
    if (busy) return false;
    busy = true;
    error = null;
    _notify();
    try {
      await block();
      _refresh();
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
    _sub?.cancel();
    event.dispose();
    participants.dispose();
    super.dispose();
  }
}
