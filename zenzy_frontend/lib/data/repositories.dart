import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'local_files.dart';
import 'models.dart';

// Repository (spec 4.5): mỗi miền một lớp, là nguồn dữ liệu duy nhất mà màn hình làm việc cùng.
// Bọc REST API, bộ nhớ đệm offline và hàng đợi gửi offline.

class AuthRepository {
  AuthRepository(this.api);
  final Api api;

  /// Đăng ký bước 1: server gửi mã 6 số tới [email]; tài khoản chỉ được tạo ở [verifySignup].
  Future<SignupCodeSent> register(String username, String password, String dob, String email) async =>
      SignupCodeSent.fromJson(await api.send('POST', 'auth/register', json: {
        'username': username,
        'password': password,
        'date_of_birth': dob,
        'email': email,
      }));

  /// Đăng ký bước 2: mã trong email tạo tài khoản và đăng nhập luôn.
  Future<AuthResponse> verifySignup(String email, String code) async =>
      AuthResponse.fromJson(await api.send('POST', 'auth/register/verify', json: {'email': email, 'code': code}));

  /// Gửi lại mã xác minh cho lần đăng ký đang chờ.
  Future<SignupCodeSent> resendSignupCode(String email) async =>
      SignupCodeSent.fromJson(await api.send('POST', 'auth/register/resend', json: {'email': email}));

  /// Quên mật khẩu bước 1: server gửi mã 6 số về email của tài khoản.
  Future<ResetCodeSent> forgotPassword(String login) async =>
      ResetCodeSent.fromJson(await api.send('POST', 'auth/password/forgot', json: {'login': login}));

  /// Quên mật khẩu bước 2: mã + mật khẩu mới, không cần mật khẩu cũ.
  Future<void> resetPassword(String login, String code, String newPassword) =>
      api.call('POST', 'auth/password/reset', json: {'login': login, 'code': code, 'new_password': newPassword});

  Future<AuthResponse> login(String username, String password) async =>
      AuthResponse.fromJson(await api.send('POST', 'auth/login', json: {'username': username, 'password': password}));

  Future<AuthResponse> google(String idToken, {String? username, String? dob}) async => AuthResponse.fromJson(
      await api.send('POST', 'auth/google', json: {
        'id_token': idToken,
        if (username != null) 'username': username,
        if (dob != null) 'date_of_birth': dob,
      }));

  Future<void> logout(String refreshToken) async {
    try {
      await api.call('POST', 'auth/logout', json: {'refresh_token': refreshToken});
    } catch (_) {}
  }

  Future<Fetched<MeResponse>> me() => api.getCached('me', 'me', MeResponse.fromJson);

  /// [currentPassword] / [idToken]: xác nhận lại, server chỉ đòi khi email thay đổi (email nhận mã quên mật khẩu).
  Future<Me> updateProfile(
      {String? displayName, String? bio, String? avatarUrl, bool clearAvatar = false, String? email, String? currentPassword, String? idToken}) async {
    final body = <String, dynamic>{
      if (email != null) 'email': email.isEmpty ? null : email,
      if (currentPassword != null && currentPassword.isNotEmpty) 'current_password': currentPassword,
      if (idToken != null) 'id_token': idToken,
      if (displayName != null) 'display_name': displayName,
      if (bio != null) 'bio': bio,
      if (clearAvatar) 'avatar_url': null else if (avatarUrl != null) 'avatar_url': avatarUrl,
    };
    return Me.fromJson(await api.send('PATCH', 'me', json: body));
  }

  /// Gửi kèm refresh token của phiên này để server giữ lại nó và đăng xuất mọi phiên khác.
  Future<void> changePassword(String current, String next) => api.call('PUT', 'me/password', json: {
        'current_password': current,
        'new_password': next,
        if (api.tokens.refresh != null) 'refresh_token': api.tokens.refresh,
      });

  Future<void> deleteAccount(String? password, String? idToken) =>
      api.call('DELETE', 'me', json: {'password': password, 'id_token': idToken});

  Future<void> guardianConsent(bool confirmed) => api.call('PUT', 'me/guardian-consent', json: {'confirmed': confirmed});
}

class UserRepository {
  UserRepository(this.api);
  final Api api;
  Future<UserProfile> profile(String id) async => UserProfile.fromJson(await api.get('users/$id'));
  Future<List<UserProfile>> search(String username) async =>
      Paged.fromJson(await api.get('users', {'username': username}), UserProfile.fromJson).items;
}

class PrivacyRepository {
  PrivacyRepository(this.api);
  final Api api;
  Future<Privacy> get() async => Privacy.fromJson(await api.get('me/privacy'));
  Future<Privacy> update(Map<String, dynamic> fields) async => Privacy.fromJson(await api.send('PUT', 'me/privacy', json: fields));
  Future<void> sendLocation(double lat, double lng, double? accuracy) =>
      api.call('PUT', 'me/location', json: {'latitude': lat, 'longitude': lng, 'accuracy': accuracy});
}

class MapRepository {
  MapRepository(this.api);
  final Api api;
  Future<Fetched<Nearby>> nearby(double lat, double lng, {int radius = 5000, String? types}) => api.getCached(
      'nearby', 'map/nearby', Nearby.fromJson, {'latitude': lat, 'longitude': lng, 'radius': radius, 'types': types});

  Future<List<SearchHit>> search(String q, double? lat, double? lng, {String? type}) async =>
      Paged.fromJson(await api.get('search', {'q': q, 'latitude': lat, 'longitude': lng, 'type': type}), SearchHit.fromJson).items;
}

class FriendRepository {
  FriendRepository(this.api);
  final Api api;
  Future<Fetched<Paged<FriendItem>>> friends([String status = 'ACCEPTED']) =>
      api.getCached('friends_$status', 'friends', (j) => Paged.fromJson(j, FriendItem.fromJson), {'status': status});
  Future<void> request(String userId) => api.call('POST', 'friends/requests', json: {'receiver_id': userId});
  Future<void> respond(String requestId, bool accept) =>
      api.call('PATCH', 'friends/requests/$requestId', json: {'action': accept ? 'ACCEPT' : 'REJECT'});
  Future<void> remove(String userId) => api.call('DELETE', 'friends/$userId');
  Future<void> setClose(String userId, bool close) => api.call('PUT', 'friends/$userId/close', json: {'close': close});
  Future<List<BlockItem>> blocks() async => Paged.fromJson(await api.get('blocks'), BlockItem.fromJson).items;
  Future<void> block(String userId) => api.call('POST', 'blocks', json: {'user_id': userId});
  Future<void> unblock(String userId) => api.call('DELETE', 'blocks/$userId');
}

class EventRepository {
  EventRepository(this.api);
  final Api api;
  Future<Event> detail(String id) async => Event.fromJson(await api.get('events/$id'));
  Future<Fetched<MyEvents>> mine() => api.getCached('my_events', 'me/events', MyEvents.fromJson);

  /// [key] được giữ qua các lần thử lại để không bao giờ tạo trùng (SEQ-03).
  Future<Event> create(Map<String, dynamic> fields, String key) async => Event.fromJson(await api.send('POST', 'events', json: fields, key: key));
  Future<Event> update(String id, Map<String, dynamic> fields) async => Event.fromJson(await api.send('PATCH', 'events/$id', json: fields));
  Future<Event> cancel(String id, String? reason) async => Event.fromJson(await api.send('POST', 'events/$id/cancel', json: {'reason': reason}));
  Future<List<Participant>> participants(String id, {String? status}) async =>
      Paged.fromJson(await api.get('events/$id/participants', {'status': status}), Participant.fromJson).items;
  Future<void> join(String id, String key) => api.call('POST', 'events/$id/requests', key: key);
  Future<void> decide(String id, String requestId, bool approve) =>
      api.call('PATCH', 'events/$id/requests/$requestId', json: {'status': approve ? 'APPROVED' : 'REJECTED'});
  Future<void> withdraw(String id) => api.call('DELETE', 'events/$id/requests/me');
  Future<void> kick(String id, String userId) => api.call('DELETE', 'events/$id/members/$userId');
}

class ShopRepository {
  ShopRepository(this.api);
  final Api api;
  Future<Shop> detail(String id) async => Shop.fromJson(await api.get('shops/$id'));
  Future<List<Shop>> mine() async => Paged.fromJson(await api.get('me/shops'), Shop.fromJson).items;
  Future<Shop> create(Map<String, dynamic> fields) async => Shop.fromJson(await api.send('POST', 'shops', json: fields));
  Future<Shop> update(String id, Map<String, dynamic> fields) async => Shop.fromJson(await api.send('PATCH', 'shops/$id', json: fields));
  Future<List<Deal>> deals(String id, {String status = 'ACTIVE'}) async =>
      Paged.fromJson(await api.get('shops/$id/deals', {'status': status}), Deal.fromJson).items;
  Future<Deal> createDeal(String id, String title, String discount, String? start, String end) async => Deal.fromJson(
      await api.send('POST', 'shops/$id/deals', json: {'title': title, 'discount': discount, 'start_time': start, 'end_time': end}));
  Future<Deal> endDeal(String id, String dealId) async =>
      Deal.fromJson(await api.send('PATCH', 'shops/$id/deals/$dealId', json: {'status': 'CANCELLED'}));
}

class PostRepository {
  PostRepository(this.api);
  final Api api;

  Future<Fetched<Paged<Post>>> feed(String feed, String? cursor, double? lat, double? lng) {
    final q = {'feed': feed, 'latitude': lat, 'longitude': lng};
    Paged<Post> parse(Json j) => Paged.fromJson(j, Post.fromJson);
    if (cursor == null) return api.getCached('feed_$feed', 'posts', parse, q);
    return api.get('posts', {...q, 'cursor': cursor}).then((j) => online(parse(j)));
  }

  Future<Post> one(String id) async => Post.fromJson(await api.get('posts/$id'));
  Future<List<Post>> byAuthor(String userId) async => Paged.fromJson(await api.get('posts', {'author_id': userId}), Post.fromJson).items;
  Future<List<Post>> saved() async => Paged.fromJson(await api.get('me/saved-posts'), Post.fromJson).items;
  Future<Post> create(String text, List<String> photos, String? place, double? lat, double? lng, String key) async => Post.fromJson(
      await api.send('POST', 'posts',
          json: {'text': text, 'photo_urls': photos, 'place_name': place, 'latitude': lat, 'longitude': lng}, key: key));
  Future<Post> edit(String id, String text) async => Post.fromJson(await api.send('PATCH', 'posts/$id', json: {'text': text}));
  Future<void> delete(String id) => api.call('DELETE', 'posts/$id');
  Future<void> like(String id, bool on) => api.call(on ? 'PUT' : 'DELETE', 'posts/$id/like');
  Future<void> save(String id, bool on) => api.call(on ? 'PUT' : 'DELETE', 'posts/$id/save');
  Future<List<Comment>> comments(String id) async => Paged.fromJson(await api.get('posts/$id/comments'), Comment.fromJson).items;
  Future<Comment> comment(String id, String text) async => Comment.fromJson(await api.send('POST', 'posts/$id/comments', json: {'text': text}));
}

class _Queued {
  _Queued(this.conversationId, this.content, this.key, this.createdAt);
  final String conversationId;
  final String content;
  final String key;
  final String createdAt;
  Json toJson() => {'conversation_id': conversationId, 'content': content, 'key': key, 'created_at': createdAt};
  factory _Queued.fromJson(Json j) => _Queued(str(j['conversation_id']), str(j['content']), str(j['key']), str(j['created_at']));
  Message asMessage() => Message(id: key, conversationId: conversationId, senderId: 'me', content: content, createdAt: createdAt, pending: true);
}

class ChatRepository {
  ChatRepository(this.api);
  final Api api;

  /// Tin viết khi offline, đang chờ gửi (NFR-06).
  final queued = ValueNotifier<List<Message>>(const []);
  List<_Queued> _queue = [];
  Future<void>? _lock;

  Future<void> loadQueue() async {
    try {
      final saved = await readLocal('chat-queue.json');
      if (saved != null) _queue = [for (final e in asJsonList(jsonDecode(saved))) _Queued.fromJson(e)];
    } catch (_) {
      _queue = [];
    }
    queued.value = [for (final q in _queue) q.asMessage()];
  }

  Future<void> _save(List<_Queued> list) async {
    _queue = list;
    queued.value = [for (final q in list) q.asMessage()];
    try {
      await writeLocal('chat-queue.json', jsonEncode([for (final q in list) q.toJson()]));
    } catch (_) {}
  }

  Future<Fetched<Paged<Conversation>>> conversations([String? type]) => api.getCached(
      'conversations_${type ?? 'ALL'}', 'conversations', (j) => Paged.fromJson(j, Conversation.fromJson), {'type': type});

  Future<Conversation> openDirect(String userId) async =>
      Conversation.fromJson(await api.send('POST', 'conversations', json: {'type': 'DIRECT', 'member_ids': [userId]}));

  Future<Conversation> createGroup(String name, List<String> members) async =>
      Conversation.fromJson(await api.send('POST', 'conversations', json: {'type': 'GROUP', 'member_ids': members, 'name': name}));

  Future<Fetched<MessagePage>> messages(String id, {String? before}) {
    if (before == null) return api.getCached('messages_$id', 'conversations/$id/messages', MessagePage.fromJson, {'limit': 50});
    return api.get('conversations/$id/messages', {'limit': 50, 'before': before}).then((j) => online(MessagePage.fromJson(j)));
  }

  Future<void> markRead(String id) async {
    try {
      await api.call('POST', 'conversations/$id/read');
    } catch (_) {}
  }

  Future<void> mute(String id, bool muted) => api.call('PATCH', 'conversations/$id', json: {'muted': muted});
  Future<void> hide(String id) => api.call('DELETE', 'conversations/$id');

  /// Gửi ngay, hoặc xếp hàng khi offline; idempotency key chống gửi trùng khi thử lại.
  Future<Message> send(String conversationId, String content) async {
    final key = Api.newKey();
    try {
      return Message.fromJson(await api.send('POST', 'conversations/$conversationId/messages', json: {'content': content}, key: key));
    } on OfflineException {
      final q = _Queued(conversationId, content, key, DateTime.now().toUtc().toIso8601String());
      await _save([..._queue, q]);
      return q.asMessage();
    }
  }

  /// Gửi các tin đang chờ theo thứ tự; dừng ở tin đầu tiên vẫn chưa gửi được.
  Future<void> flush() async {
    while (_lock != null) {
      await _lock;
    }
    final done = Completer<void>();
    _lock = done.future;
    try {
      var rest = List.of(_queue);
      while (rest.isNotEmpty) {
        final q = rest.first;
        try {
          await api.send('POST', 'conversations/${q.conversationId}/messages', json: {'content': q.content}, key: q.key);
        } on OfflineException {
          break;
        } on ApiException {
          // Server từ chối (ví dụ đã bị chặn): bỏ tin để hàng đợi không kẹt.
        }
        rest = rest.sublist(1);
      }
      await _save(rest);
    } finally {
      _lock = null;
      done.complete();
    }
  }
}

class NotificationRepository {
  NotificationRepository(this.api);
  final Api api;
  Future<Fetched<NotificationPage>> list() => api.getCached('notifications', 'notifications', NotificationPage.fromJson);
  Future<void> readAll() => api.call('POST', 'notifications/read-all');
  Future<void> read(String id) => api.call('PATCH', 'notifications/$id', json: {'read': true});
  Future<Map<String, bool>> settings() async => boolMap(await api.get('me/notification-settings'));
  Future<Map<String, bool>> setSetting(String type, bool on) async => boolMap(await api.send('PUT', 'me/notification-settings', json: {type: on}));
}

class ReportRepository {
  ReportRepository(this.api);
  final Api api;
  Future<ReportResult> report(String targetType, String targetId, String reason, String note) async => ReportResult.fromJson(await api.send(
      'POST', 'reports',
      json: {'target_type': targetType, 'target_id': targetId, 'reason': reason, 'note': note}, key: Api.newKey()));
}
