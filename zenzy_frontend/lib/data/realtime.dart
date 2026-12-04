import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'models.dart';

/// Sự kiện server gửi xuống qua kênh Socket.IO (spec 5.3.11).
sealed class RtEvent {
  const RtEvent();
}

class LocationUpdate extends RtEvent {
  const LocationUpdate(this.userId, this.latitude, this.longitude, this.updatedAt);
  final String userId;
  final double latitude;
  final double longitude;
  final String updatedAt;
}

class LocationHide extends RtEvent {
  const LocationHide(this.userId);
  final String userId;
}

class EventChanged extends RtEvent {
  const EventChanged(this.eventId, this.status);
  final String eventId;
  final String? status;
}

class ChatMessage extends RtEvent {
  const ChatMessage(this.message, {this.senderName});
  final Message message;

  /// Tên hiển thị của người gửi (để hiện banner tin nhắn mà không phải gọi thêm API).
  final String? senderName;
}

class NewNotification extends RtEvent {
  const NewNotification(this.notification);
  final AppNotification notification;
}

/// Client Socket.IO. Kết nối tới host của API (không có /v1) với `auth: { token }`. Khi socket mất, các
/// màn hình vẫn làm mới qua REST (spec 4.2).
class Realtime {
  Realtime(this.apiBaseUrl, this.accessToken, this.refresh);

  final String apiBaseUrl;
  final String? Function() accessToken;

  /// Làm mới access token (dùng chung khoá với REST) khi socket báo lỗi xác thực.
  final Future<String?> Function(String? stale) refresh;

  final _events = StreamController<RtEvent>.broadcast();
  Stream<RtEvent> get events => _events.stream;

  final connected = ValueNotifier(false);
  io.Socket? _socket;

  String get _origin {
    final u = Uri.parse(apiBaseUrl);
    return '${u.scheme}://${u.authority}';
  }

  void connect() {
    final token = accessToken();
    if (token == null) return;
    disconnect();
    final s = io.io(
      _origin,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .enableForceNew()
          .enableReconnection()
          .setReconnectionDelay(2000)
          .disableAutoConnect()
          .build(),
    );
    s.onConnect((_) => connected.value = true);
    s.onDisconnect((_) => connected.value = false);
    s.on('connection:error', (_) async {
      // Thường là access token hết hạn: làm mới (một lần, chung với REST) rồi kết nối lại.
      if (await refresh(token) != null) connect();
    });
    s.on('location:update', (d) {
      final o = asJson(d);
      _events.add(LocationUpdate(str(o['user_id']), dbl(o['latitude']), dbl(o['longitude']), str(o['updated_at'])));
    });
    s.on('location:hide', (d) => _events.add(LocationHide(str(asJson(d)['user_id']))));
    void onEvent(dynamic d) {
      final o = asJson(d);
      _events.add(EventChanged(str(o['id']), strOrNull(o['status'])));
    }

    s.on('event:created', onEvent);
    s.on('event:updated', onEvent);
    s.on('chat:message', (d) {
      final o = asJson(d);
      final m = asJson(o['message']);
      if (m.isNotEmpty) _events.add(ChatMessage(Message.fromJson(m), senderName: strOrNull(o['sender_name'])));
    });
    s.on('notification:new', (d) => _events.add(NewNotification(AppNotification.fromJson(asJson(d)))));
    _socket = s;
    s.connect();
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    connected.value = false;
  }
}
