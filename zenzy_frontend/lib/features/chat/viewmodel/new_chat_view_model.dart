import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models.dart';
import '../../../data/repositories.dart' show FriendRepository;
import '../data/chat_repository.dart';

/// Bắt đầu chat 1-1 với một người bạn, hoặc tạo nhóm bạn bè.
class NewChatViewModel extends ChangeNotifier {
  NewChatViewModel(this._repo, FriendRepository friends) {
    _friends = LoadVM<Paged<FriendItem>>(friends.friends)..addListener(notifyListeners);
  }

  final ChatRepository _repo;
  late final LoadVM<Paged<FriendItem>> _friends;

  /// Đang tạo nhóm (true) hay chat 1-1 (false).
  bool group = false;
  String groupName = '';
  final _chosen = <String>{};

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  Ui<Paged<FriendItem>> get state => _friends.state;
  List<FriendItem> get friends => _friends.value?.items ?? const [];
  int get chosenCount => _chosen.length;
  bool isChosen(String userId) => _chosen.contains(userId);
  bool get canCreateGroup => _chosen.isNotEmpty && groupName.trim().isNotEmpty;

  void setGroup(bool v) {
    group = v;
    notifyListeners();
  }

  void setGroupName(String v) {
    groupName = v;
    notifyListeners();
  }

  /// Chọn / bỏ chọn một người bạn cho nhóm.
  void toggle(String userId) {
    if (!_chosen.remove(userId)) _chosen.add(userId);
    notifyListeners();
  }

  Future<void> reload() => _friends.reload();

  /// Mở (hoặc tạo) hội thoại 1-1 với [userId]. Trả về null nếu thất bại (xem [error]).
  Future<Conversation?> openDirect(String userId) => _try(() => _repo.openDirect(userId));

  /// Tạo nhóm với những người đã chọn. Trả về null nếu chưa đủ thông tin hoặc thất bại.
  Future<Conversation?> createGroup() async {
    if (!canCreateGroup) return null;
    return _try(() => _repo.createGroup(groupName.trim(), _chosen.toList()));
  }

  Future<Conversation?> _try(Future<Conversation> Function() block) async {
    error = null;
    try {
      return await block();
    } catch (e) {
      error = e;
      return null;
    }
  }

  @override
  void dispose() {
    _friends.dispose();
    super.dispose();
  }
}
