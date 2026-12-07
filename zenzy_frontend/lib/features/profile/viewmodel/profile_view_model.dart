import 'package:flutter/foundation.dart';

import '../../../core/state/load_state.dart';
import '../../../data/api.dart' show online;
import '../../../data/models.dart';
import '../../chat/data/chat_repository.dart';
import '../../events/data/event_repository.dart';
import '../../feed/data/post_repository.dart';
import '../../friends/data/friend_repository.dart';
import '../data/account_session.dart';
import '../data/user_repository.dart';

enum ProfileTab { posts, saved }

/// Hồ sơ của chính mình (UC-02): thông tin tài khoản và lưới bài đã đăng / đã lưu.
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel(this._session, this._posts, {EventRepository? events}) {
    _session.me.addListener(_notify);
    load();
    if (events != null) _loadNextEvent(events);
  }

  /// Sự kiện gần nhất mình tổ chức hoặc tham gia mà chưa kết thúc; null nếu không có hoặc chưa tải xong.
  Event? nextEvent;

  Future<void> _loadNextEvent(EventRepository events) async {
    try {
      nextEvent = soonestEvent((await events.mine()).value, DateTime.now());
      _notify();
    } catch (_) {}
  }

  static Event? soonestEvent(MyEvents mine, DateTime now) {
    final open = [
      ...mine.hosted,
      ...mine.joined.where((e) => e.myStatus != 'PENDING'),
    ].where((e) => (e.status == 'OPEN' || e.status == 'FULL') && (DateTime.tryParse(e.endTime)?.isAfter(now) ?? false)).toList()
      ..sort((a, b) => DateTime.parse(a.startTime).compareTo(DateTime.parse(b.startTime)));
    return open.firstOrNull;
  }

  final AccountSession _session;
  final PostRepository _posts;

  ProfileTab tab = ProfileTab.posts;

  /// Bài của tab đang chọn; null khi đang tải.
  List<Post>? posts;

  int _generation = 0;
  bool _disposed = false;

  Me? get me => _session.me.value;

  void selectTab(ProfileTab t) {
    if (t == tab) return;
    tab = t;
    load();
  }

  /// Tải lại hồ sơ rồi tải bài của tab đang chọn. Lỗi tải bài thì hiện lưới rỗng.
  Future<void> load() async {
    final gen = ++_generation;
    await _session.refreshMe();
    final id = me?.id;
    if (id == null || _disposed || gen != _generation) return;
    posts = null;
    _notify();
    List<Post> r;
    try {
      r = tab == ProfileTab.posts ? await _posts.byAuthor(id) : await _posts.saved();
    } catch (_) {
      r = const [];
    }
    // Người dùng đã đổi tab trong lúc chờ: bỏ kết quả cũ.
    if (_disposed || gen != _generation) return;
    posts = r;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session.me.removeListener(_notify);
    super.dispose();
  }
}

/// Hồ sơ của người khác (UC-02) và các thao tác xã hội với họ (UC-05): kết bạn, bạn thân, chặn.
class UserProfileViewModel extends ChangeNotifier {
  UserProfileViewModel(this._users, this._friends, PostRepository posts, this._chat, this.userId) {
    _profile = LoadVM<UserProfile>(() async => online(await _users.profile(userId)))..addListener(_notify);
    // Bài đăng tải riêng: lỗi thì hiện lưới rỗng, không chặn việc xem hồ sơ.
    posts.byAuthor(userId).then((p) => _setPosts(p), onError: (_) => _setPosts(const []));
  }

  final UserRepository _users;
  final FriendRepository _friends;
  final ChatRepository _chat;
  final String userId;
  late final LoadVM<UserProfile> _profile;

  /// Bài của người này; null khi đang tải.
  List<Post>? posts;

  /// Lỗi của thao tác gần nhất, null nếu thành công.
  Object? error;

  bool _disposed = false;

  Ui<UserProfile> get state => _profile.state;

  void _setPosts(List<Post> p) {
    posts = p;
    _notify();
  }

  Future<bool> addFriend() => _act(() => _friends.request(userId));

  /// Huỷ lời mời mình đã gửi, hoặc huỷ kết bạn.
  Future<bool> removeFriend() => _act(() => _friends.remove(userId));
  Future<bool> respond(UserProfile u, bool accept) => _act(() => _friends.respond(u.friendRequestId!, accept));
  Future<bool> toggleCloseFriend(UserProfile u) => _act(() => _friends.setClose(userId, !u.closeFriend));

  /// Mở (hoặc tạo) hội thoại 1-1 với người này. Trả về null nếu thất bại (xem [error]).
  Future<Conversation?> openChat() async {
    error = null;
    try {
      return await _chat.openDirect(userId);
    } catch (e) {
      error = e;
      return null;
    }
  }

  /// Chặn: tình bạn kết thúc và người này không còn thấy vị trí, hồ sơ hay sự kiện của mình.
  Future<bool> block() => _act(() => _friends.block(userId));
  Future<bool> unblock() => _act(() => _friends.unblock(userId));

  Future<bool> _act(Future<void> Function() block) async {
    error = null;
    try {
      await block();
      if (!_disposed) _profile.reload(silent: true);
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
    _profile.dispose();
    super.dispose();
  }
}
