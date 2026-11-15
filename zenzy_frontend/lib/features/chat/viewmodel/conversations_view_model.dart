import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models.dart';
import '../../../data/realtime.dart';
import '../data/chat_repository.dart';

enum ConversationsTab {
  all(null),
  groups('GROUP'),
  events('EVENT');

  const ConversationsTab(this.type);

  /// Giá trị gửi cho API; null là mọi loại.
  final String? type;
}

/// Danh sách hội thoại (UC-06): lọc theo loại, tự làm mới khi có tin mới, tắt tiếng và ẩn hội thoại.
class ConversationsViewModel extends ChangeNotifier {
  ConversationsViewModel(this._repo, Stream<RtEvent> realtime) {
    _list = _newList();
    _sub = realtime.listen((e) {
      if (e is ChatMessage) _list.reload(silent: true);
    });
  }

  final ChatRepository _repo;
  late LoadVM<Paged<Conversation>> _list;
  StreamSubscription<RtEvent>? _sub;
  bool _disposed = false;

  ConversationsTab tab = ConversationsTab.all;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  LoadVM<Paged<Conversation>> _newList() => LoadVM(() => _repo.conversations(tab.type))..addListener(_notify);

  Ui<Paged<Conversation>> get state => _list.state;
  List<Conversation> get conversations => _list.value?.items ?? const [];

  /// Dữ liệu đang hiện lấy từ bộ nhớ đệm vì mất mạng (NFR-05).
  bool get offline => switch (_list.state) { Ready<Paged<Conversation>>(:final offline) => offline, _ => false };

  void selectTab(ConversationsTab t) {
    if (t == tab) return;
    tab = t;
    _list.dispose();
    _list = _newList();
    _notify();
  }

  Future<void> reload() => _list.reload();

  /// Kéo để làm mới: giữ danh sách đang hiện trong lúc tải.
  Future<void> refresh() => _list.reload(silent: true);

  /// Bật / tắt tiếng một hội thoại.
  Future<bool> toggleMute(Conversation c) => _act(() => _repo.mute(c.id, !c.muted));

  /// Gỡ hội thoại khỏi danh sách của mình.
  Future<bool> hide(Conversation c) => _act(() => _repo.hide(c.id));

  Future<bool> _act(Future<void> Function() block) async {
    error = null;
    try {
      await block();
      if (!_disposed) _list.reload(silent: true);
      return true;
    } catch (e) {
      error = e;
      return false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _list.dispose();
    super.dispose();
  }
}
