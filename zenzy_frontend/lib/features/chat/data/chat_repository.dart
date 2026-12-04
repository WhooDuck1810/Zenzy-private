import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../data/api.dart';
import '../../../data/local_files.dart';
import '../../../data/models.dart';

/// Một tin nhắn viết khi offline, lưu trên máy cho tới khi gửi được.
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

/// Repository của miền Chat (spec 4.5, COMP-08): hội thoại, tin nhắn và hàng đợi gửi offline (NFR-06).
class ChatRepository {
  ChatRepository(this._api);
  final Api _api;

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

  /// Cuộc trò chuyện đã tắt tiếng (biết được từ lần tải danh sách gần nhất): không bật banner hay thông báo.
  final mutedIds = <String>{};

  Future<Fetched<Paged<Conversation>>> conversations([String? type]) async {
    final r = await _api.getCached(
        'conversations_${type ?? 'ALL'}', 'conversations', (j) => Paged.fromJson(j, Conversation.fromJson), {'type': type});
    for (final c in r.value.items) {
      c.muted ? mutedIds.add(c.id) : mutedIds.remove(c.id);
    }
    return r;
  }

  Future<Conversation> openDirect(String userId) async =>
      Conversation.fromJson(await _api.send('POST', 'conversations', json: {'type': 'DIRECT', 'member_ids': [userId]}));

  Future<Conversation> createGroup(String name, List<String> members) async =>
      Conversation.fromJson(await _api.send('POST', 'conversations', json: {'type': 'GROUP', 'member_ids': members, 'name': name}));

  Future<Fetched<MessagePage>> messages(String id, {String? before}) {
    if (before == null) return _api.getCached('messages_$id', 'conversations/$id/messages', MessagePage.fromJson, {'limit': 50});
    return _api.get('conversations/$id/messages', {'limit': 50, 'before': before}).then((j) => online(MessagePage.fromJson(j)));
  }

  Future<void> markRead(String id) async {
    try {
      await _api.call('POST', 'conversations/$id/read');
    } catch (_) {}
  }

  Future<void> mute(String id, bool muted) async {
    await _api.call('PATCH', 'conversations/$id', json: {'muted': muted});
    muted ? mutedIds.add(id) : mutedIds.remove(id);
  }
  Future<void> hide(String id) => _api.call('DELETE', 'conversations/$id');

  /// Gửi ngay, hoặc xếp hàng khi offline; idempotency key chống gửi trùng khi thử lại.
  Future<Message> send(String conversationId, String content) async {
    final key = Api.newKey();
    try {
      return Message.fromJson(await _api.send('POST', 'conversations/$conversationId/messages', json: {'content': content}, key: key));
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
          await _api.send('POST', 'conversations/${q.conversationId}/messages', json: {'content': q.content}, key: q.key);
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
