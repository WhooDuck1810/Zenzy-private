import 'package:flutter/foundation.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/friends/data/friend_repository.dart';
import 'package:zenzy_frontend/features/profile/data/user_repository.dart';
import 'package:zenzy_frontend/features/chat/data/chat_repository.dart';
import 'package:zenzy_frontend/features/chat/data/chat_session.dart';

Message aMessage(String id, {String conversation = 'c1', String sender = 'u2', String at = '2026-11-15T10:00:00Z', bool pending = false}) =>
    Message(id: id, conversationId: conversation, senderId: sender, content: 'text $id', createdAt: at, pending: pending);

Conversation aConversation(String id, {String type = 'DIRECT', bool muted = false}) => Conversation(id: id, type: type, muted: muted);

/// Repository giả: ghi lại các lần gọi và trả dữ liệu dựng sẵn, không chạm tới mạng hay ổ đĩa.
class FakeChatRepository implements ChatRepository {
  @override
  final ValueNotifier<List<Message>> queued = ValueNotifier(const []);

  @override
  final mutedIds = <String>{};

  List<Conversation> conversationList = const [];
  bool conversationsOffline = false;

  /// Trang tin mới nhất và các trang cũ hơn theo con trỏ `before`.
  MessagePage latest = const MessagePage([], null);
  final older = <String, MessagePage>{};
  bool messagesOffline = false;

  /// Khi true, `send` xếp tin vào hàng đợi như lúc mất mạng.
  bool offline = false;
  Object? failWith;
  final failOn = <String, Object>{};
  final calls = <String>[];
  int _sent = 0;

  void _record(String name, [String detail = '']) {
    calls.add(detail.isEmpty ? name : '$name:$detail');
    final e = failOn[name] ?? failWith;
    if (e != null) throw e;
  }

  @override
  Future<void> loadQueue() async {}

  @override
  Future<Fetched<Paged<Conversation>>> conversations([String? type]) async {
    _record('conversations', '$type');
    return Fetched(Paged(conversationList, null), offline: conversationsOffline);
  }

  @override
  Future<Conversation> openDirect(String userId) async {
    _record('openDirect', userId);
    return aConversation('direct_$userId');
  }

  @override
  Future<Conversation> createGroup(String name, List<String> members) async {
    _record('createGroup', '$name|${members.join(',')}');
    return Conversation(id: 'g1', type: 'GROUP', name: name);
  }

  @override
  Future<Fetched<MessagePage>> messages(String id, {String? before}) async {
    _record('messages', before == null ? id : '$id|$before');
    return Fetched(before == null ? latest : (older[before] ?? const MessagePage([], null)), offline: messagesOffline);
  }

  @override
  Future<void> markRead(String id) async => calls.add('markRead:$id');

  @override
  Future<void> mute(String id, bool muted) async => _record('mute', '$id|$muted');

  @override
  Future<void> hide(String id) async => _record('hide', id);

  @override
  Future<Message> send(String conversationId, String content) async {
    _record('send', content);
    final n = ++_sent;
    if (offline) {
      final m = Message(id: 'q$n', conversationId: conversationId, senderId: 'me', content: content, createdAt: '2026-11-15T12:00:0${n}Z', pending: true);
      queued.value = [...queued.value, m];
      return m;
    }
    return Message(id: 's$n', conversationId: conversationId, senderId: 'me1', content: content, createdAt: '2026-11-15T12:00:0${n}Z');
  }

  @override
  Future<void> flush() async => calls.add('flush');
}

class FakeChatSession implements ChatSession {
  @override
  String? activeConversation;
}

class FakeUsers implements UserRepository {
  final names = <String, String>{};
  Object? failWith;
  final asked = <String>[];

  @override
  Future<UserProfile> profile(String id) async {
    asked.add(id);
    final e = failWith;
    if (e != null) throw e;
    return UserProfile(user: PublicUser(id: id, username: id, displayName: names[id] ?? id.toUpperCase()));
  }

  @override
  Future<List<UserProfile>> search(String username) => throw UnimplementedError();
}

class FakeFriends implements FriendRepository {
  List<FriendItem> items = const [];
  Object? failWith;

  @override
  Future<Fetched<Paged<FriendItem>>> friends([String status = 'ACCEPTED']) async {
    final e = failWith;
    if (e != null) throw e;
    return Fetched(Paged(items, null));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
