import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart';
import '../../../data/models.dart';
import '../../profile/data/user_repository.dart';
import '../data/friend_repository.dart';

enum FriendsTab { friends, requests, find }

/// Bạn bè (UC-05): danh sách bạn, lời mời đang chờ và tìm người theo username.
class FriendsViewModel extends ChangeNotifier {
  FriendsViewModel(
    this._repo,
    this._users, {
    this.tab = FriendsTab.friends,
    this.debounce = const Duration(milliseconds: 300),
  }) {
    _friends = LoadVM<Paged<FriendItem>>(() => _repo.friends('ACCEPTED'))..addListener(_notify);
    _pending = LoadVM<Paged<FriendItem>>(() => _repo.friends('PENDING'))..addListener(_notify);
  }

  /// Server chỉ tìm người khi có ít nhất chừng này ký tự (chống dò danh sách người dùng).
  static const minQuery = 3;

  final FriendRepository _repo;
  final UserRepository _users;
  final Duration debounce;
  late final LoadVM<Paged<FriendItem>> _friends;
  late final LoadVM<Paged<FriendItem>> _pending;

  FriendsTab tab;

  /// Chữ đang gõ ở ô tìm (luôn là chữ thường).
  String query = '';
  List<UserProfile> results = const [];

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  Object? _searchError;
  Timer? _timer;
  bool _disposed = false;

  Ui<Paged<FriendItem>> get friendsState => _friends.state;
  Ui<Paged<FriendItem>> get pendingState => _pending.state;
  List<FriendItem> get friends => _friends.value?.items ?? const [];
  List<FriendItem> get pending => _pending.value?.items ?? const [];

  /// Số lời mời người khác gửi cho mình (hiện trên tab Lời mời).
  int get incomingCount => pending.where((f) => f.direction == 'INCOMING').length;

  /// Đã gõ nhưng chưa đủ ký tự để tìm.
  bool get queryTooShort => query.trim().isNotEmpty && query.trim().length < minQuery;

  /// Đã gõ đủ ký tự mà không có kết quả.
  bool get noResults => query.trim().length >= minQuery && results.isEmpty;

  void selectTab(FriendsTab t) {
    if (t == tab) return;
    tab = t;
    _notify();
  }

  Future<void> reloadFriends() => _friends.reload();
  Future<void> reloadPending() => _pending.reload();

  // ---- tìm người ------------------------------------------------------------------------------

  void setQuery(String v) {
    query = v.toLowerCase();
    _timer?.cancel();
    if (query.trim().length < minQuery) {
      results = const [];
      _notify();
      return;
    }
    _notify();
    _timer = Timer(debounce, _search);
  }

  Future<void> _search() async {
    final q = query.trim();
    List<UserProfile> found;
    try {
      found = await _users.search(q);
    } catch (e) {
      found = const [];
      // Chỉ báo khi bị giới hạn tần suất; các lỗi khác coi như không có kết quả.
      if (e is ApiException && e.status == 429) _searchError = e;
    }
    if (_disposed) return;
    results = found;
    _notify();
  }

  /// Lấy (và xoá) lỗi giới hạn tần suất của lần tìm gần nhất, để màn hình báo một lần.
  Object? takeSearchError() {
    final e = _searchError;
    _searchError = null;
    return e;
  }

  // ---- thao tác -------------------------------------------------------------------------------

  Future<bool> sendRequest(String userId) => _act(() => _repo.request(userId));
  Future<bool> accept(FriendItem f) => _act(() => _repo.respond(f.requestId, true));
  Future<bool> decline(FriendItem f) => _act(() => _repo.respond(f.requestId, false));

  /// Huỷ lời mời mình đã gửi.
  Future<bool> cancelRequest(FriendItem f) => _act(() => _repo.remove(f.user.id));
  Future<bool> toggleCloseFriend(FriendItem f) => _act(() => _repo.setClose(f.user.id, !f.closeFriend));

  Future<bool> _act(Future<void> Function() block) async {
    error = null;
    try {
      await block();
      if (!_disposed) {
        _friends.reload(silent: true);
        _pending.reload(silent: true);
      }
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
    _timer?.cancel();
    _friends.dispose();
    _pending.dispose();
    super.dispose();
  }
}
