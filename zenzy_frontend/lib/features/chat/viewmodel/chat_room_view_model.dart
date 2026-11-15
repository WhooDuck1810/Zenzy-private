import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/models.dart';
import '../../../data/realtime.dart';
import '../../../data/repositories.dart' show UserRepository;
import '../data/chat_repository.dart';
import '../data/chat_session.dart';

/// Tên người gửi đã tra, dùng chung giữa các phòng chat để không hỏi server lại.
final _sharedSenders = <String, PublicUser>{};

/// Một phòng chat (UC-06): tải tin, nhận tin realtime, tải tin cũ hơn, gửi tin và hàng đợi offline (NFR-06).
class ChatRoomViewModel extends ChangeNotifier {
  ChatRoomViewModel(
    this._repo,
    this._users,
    this._session, {
    required Stream<RtEvent> realtime,
    required this.conversationId,
    required this.isGroup,
    required this.myId,
    Map<String, PublicUser>? senderCache,
  }) : _senders = senderCache ?? _sharedSenders {
    _session.activeConversation = conversationId;
    load();
    _sub = realtime.listen((e) {
      if (e is ChatMessage && e.message.conversationId == conversationId) {
        _merge([e.message]);
        _repo.markRead(conversationId);
      }
    });
    _queuedBefore = _repo.queued.value.length;
    _repo.queued.addListener(_onQueue);
  }

  final ChatRepository _repo;
  final UserRepository _users;
  final ChatSession _session;
  final String conversationId;

  /// Chat nhóm hoặc chat sự kiện: hiện tên người gửi trên mỗi tin.
  final bool isGroup;
  final String? myId;
  final Map<String, PublicUser> _senders;

  final _messages = <Message>[];
  bool loading = true;
  bool offline = false;

  /// Lỗi của lần tải đầu, null nếu tải được.
  Object? loadError;

  /// Lỗi của thao tác gần nhất (gửi, tắt tiếng), null nếu thành công.
  Object? error;

  /// Chữ đang gõ trong ô nhập.
  String draft = '';

  String? _olderCursor;
  StreamSubscription<RtEvent>? _sub;
  int _queuedBefore = 0;
  bool _disposed = false;

  /// Tin đang chờ gửi của phòng này, mới nhất trước.
  List<Message> get pending => [
        for (final m in _repo.queued.value)
          if (m.conversationId == conversationId) m,
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Mọi tin cần hiện, mới nhất trước: tin chờ gửi rồi tới tin đã gửi.
  List<Message> get shown => [...pending, ..._messages];

  /// Hiện banner offline khi dữ liệu lấy từ bộ nhớ đệm hoặc còn tin chưa gửi được.
  bool get showOffline => offline || _repo.queued.value.isNotEmpty;

  bool get canSend => draft.trim().isNotEmpty;

  bool isMine(Message m) => m.pending || m.senderId == myId;

  /// Tên hiển thị của người gửi; rỗng khi chưa tra xong.
  String senderName(String userId) => _senders[userId]?.displayName ?? '';

  void setDraft(String v) {
    draft = v;
    _notify();
  }

  // ---- tải ------------------------------------------------------------------------------------

  Future<void> load() async {
    try {
      final f = await _repo.messages(conversationId);
      if (_disposed) return;
      _messages.clear();
      _merge(f.value.items);
      _olderCursor = f.value.nextBefore;
      offline = f.offline;
      loadError = null;
    } catch (e) {
      loadError = e;
    }
    loading = false;
    _notify();
    _repo.markRead(conversationId);
  }

  /// Tải trang tin cũ hơn (khi cuộn gần tới đầu). Không làm gì nếu đã hết hoặc đang tải.
  Future<void> loadOlder() async {
    final before = _olderCursor;
    if (before == null) return;
    _olderCursor = null;
    try {
      final f = await _repo.messages(conversationId, before: before);
      if (_disposed) return;
      _merge(f.value.items);
      _olderCursor = f.value.nextBefore;
    } catch (_) {
      // Tải tin cũ là tuỳ chọn; lỗi thì dừng ở những gì đang có.
    }
  }

  /// Tin gửi từ hàng đợi offline quay về qua socket; làm mới khi hàng đợi của phòng này trống.
  void _onQueue() {
    final q = _repo.queued.value;
    if (q.length < _queuedBefore && !q.any((m) => m.conversationId == conversationId)) {
      _repo.messages(conversationId).then((f) {
        if (_disposed) return;
        offline = f.offline;
        _merge(f.value.items);
      }, onError: (_) {});
    }
    _queuedBefore = q.length;
    _notify();
  }

  void _merge(List<Message> items) {
    final ids = {for (final m in _messages) m.id};
    _messages.addAll(items.where((m) => !ids.contains(m.id)));
    _messages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (isGroup) _loadSenders();
    _notify();
  }

  void _loadSenders() {
    for (final id in {for (final m in _messages) m.senderId}) {
      if (id == myId || _senders.containsKey(id)) continue;
      // Giữ chỗ để không tra cùng một người hai lần.
      _senders[id] = PublicUser(id: id, username: '', displayName: '');
      _users.profile(id).then((p) {
        _senders[id] = p.user;
        _notify();
      }, onError: (_) {
        _senders.remove(id);
      });
    }
  }

  // ---- thao tác -------------------------------------------------------------------------------

  /// Gửi chữ đang gõ. Mất mạng thì tin vào hàng đợi và vẫn tính là thành công; server từ chối thì chữ
  /// được trả lại ô nhập.
  Future<bool> send() async {
    final text = draft.trim();
    if (text.isEmpty) return false;
    draft = '';
    error = null;
    _notify();
    try {
      final m = await _repo.send(conversationId, text);
      if (!m.pending && !_disposed) _merge([m]);
      return true;
    } catch (e) {
      draft = text;
      error = e;
      _notify();
      return false;
    }
  }

  Future<bool> mute() async {
    error = null;
    try {
      await _repo.mute(conversationId, true);
      return true;
    } catch (e) {
      error = e;
      return false;
    }
  }

  /// Thử gửi lại các tin đang chờ.
  Future<void> flush() => _repo.flush();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_session.activeConversation == conversationId) _session.activeConversation = null;
    _sub?.cancel();
    _repo.queued.removeListener(_onQueue);
    super.dispose();
  }
}
