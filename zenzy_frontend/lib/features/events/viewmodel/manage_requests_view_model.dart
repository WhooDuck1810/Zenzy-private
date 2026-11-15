import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart' show online;
import '../../../data/models.dart';
import '../data/event_repository.dart';

/// Ba nhóm người trên màn quản lý của người tổ chức.
enum ParticipantTab { requests, members, history }

/// Người tổ chức xem yêu cầu và thành viên (UC-11: duyệt, từ chối, mời ra).
class ManageRequestsViewModel extends ChangeNotifier {
  ManageRequestsViewModel(this._repo, this.eventId) {
    participants = LoadVM<List<Participant>>(() async => online(await _repo.participants(eventId)))..addListener(notifyListeners);
  }

  final EventRepository _repo;
  final String eventId;
  late final LoadVM<List<Participant>> participants;
  bool _disposed = false;

  ParticipantTab tab = ParticipantTab.requests;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  Ui<List<Participant>> get state => participants.state;

  void selectTab(ParticipantTab t) {
    if (tab == t) return;
    tab = t;
    notifyListeners();
  }

  /// Những người thuộc tab đang chọn.
  List<Participant> get visible => [
        for (final p in participants.value ?? const <Participant>[])
          if (_inTab(p)) p,
      ];

  bool _inTab(Participant p) => switch (tab) {
        ParticipantTab.requests => p.status == 'PENDING',
        ParticipantTab.members => p.status == 'APPROVED',
        ParticipantTab.history => p.status != 'PENDING' && p.status != 'APPROVED',
      };

  Future<void> reload() => participants.reload();

  Future<bool> approve(Participant p) => _act(() => _repo.decide(eventId, p.requestId, true));

  Future<bool> decline(Participant p) => _act(() => _repo.decide(eventId, p.requestId, false));

  /// Mời một thành viên ra; người đó không xin tham gia lại được.
  Future<bool> remove(Participant p) => _act(() => _repo.kick(eventId, p.user.id));

  Future<bool> _act(Future<void> Function() block) async {
    error = null;
    try {
      await block();
      if (!_disposed) participants.reload(silent: true);
      return true;
    } catch (e) {
      error = e;
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    participants.dispose();
    super.dispose();
  }
}
