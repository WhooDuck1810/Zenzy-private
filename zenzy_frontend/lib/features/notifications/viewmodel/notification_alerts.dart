import 'dart:async';

import '../../../data/realtime.dart';

/// Một cảnh báo cần hiện: banner gọn trong app hoặc thông báo của hệ điều hành.
class Alert {
  const Alert({required this.key, required this.type, required this.body, this.sender, required this.data});

  /// Khoá chống trùng (id thông báo, hoặc id tin nhắn).
  final String key;

  /// Loại thông báo (spec UC-22), dùng để chọn tiêu đề và biểu tượng.
  final String type;

  /// Nội dung đã rút gọn.
  final String body;

  /// Tên người gửi với tin nhắn chat (tiêu đề của cảnh báo).
  final String? sender;

  /// Dữ liệu để mở đúng màn hình khi bấm vào (giống payload của thông báo trong danh sách).
  final Map<String, String> data;

  /// Số nguyên ổn định cho id của thông báo hệ thống (thông báo mới cùng khoá thay thông báo cũ).
  int get systemId => key.hashCode & 0x7fffffff;
}

/// Quyết định cảnh báo nào hiện và hiện ở đâu (UC-22, UC-06 bước 4):
///
/// - App đang mở: banner gọn ở đầu màn hình, tự ẩn.
/// - App ở nền (còn chạy, socket còn kết nối): thông báo của hệ điều hành.
/// - Không hiện: tin của chính mình, cuộc trò chuyện đang mở hoặc đã tắt tiếng, loại đã tắt trong Cài đặt
///   thông báo, và mỗi thông báo chỉ hiện một lần.
///
/// Khi app đã tắt hẳn thì không còn socket: server gửi FCM thay (xem `NotificationsService.notify`).
class NotificationAlerts {
  NotificationAlerts({
    required Stream<RtEvent> events,
    required this.myId,
    required this.activeConversation,
    required this.isMuted,
    required this.typeEnabled,
    required this.inForeground,
    required this.showBanner,
    required this.showSystem,
    this.onNotificationsScreen,
  }) {
    _sub = events.listen(handle);
  }

  final String? Function() myId;
  final String? Function() activeConversation;
  final bool Function(String conversationId) isMuted;
  final bool Function(String type) typeEnabled;
  final bool Function() inForeground;
  final void Function(Alert alert) showBanner;
  final void Function(Alert alert) showSystem;

  /// Đang xem danh sách thông báo: danh sách tự cập nhật nên không cần banner.
  final bool Function()? onNotificationsScreen;

  late final StreamSubscription<RtEvent> _sub;
  final _seen = <String>{};

  /// Độ dài tối đa của nội dung trong banner và thông báo.
  static const maxBody = 120;

  void handle(RtEvent e) {
    final alert = switch (e) {
      NewNotification(:final notification) => Alert(
          key: notification.id,
          type: notification.type,
          body: shorten(notification.message),
          data: {
            'type': notification.type,
            'notification_id': notification.id,
            for (final k in const ['event_id', 'conversation_id', 'user_id', 'shop_id'])
              if (notification.field(k) != null) k: notification.field(k)!,
          },
        ),
      ChatMessage(:final message, :final senderName) => _chatAlert(message.id, message.conversationId, message.senderId, message.content, senderName),
      _ => null,
    };
    if (alert == null || !typeEnabled(alert.type) || !_seen.add(alert.key)) return;
    if (_seen.length > 200) _seen.remove(_seen.first);
    if (inForeground()) {
      if (alert.type != 'CHAT_MESSAGE' && (onNotificationsScreen?.call() ?? false)) return;
      showBanner(alert);
    } else {
      showSystem(alert);
    }
  }

  Alert? _chatAlert(String id, String conversationId, String senderId, String content, String? senderName) {
    if (senderId == myId()) return null;
    if (isMuted(conversationId)) return null;
    // Đang mở đúng cuộc trò chuyện này và đang nhìn màn hình: tin đã hiện trong khung chat.
    if (activeConversation() == conversationId && inForeground()) return null;
    return Alert(
      key: 'msg:$id',
      type: 'CHAT_MESSAGE',
      body: shorten(content),
      sender: senderName,
      data: {'type': 'CHAT_MESSAGE', 'conversation_id': conversationId},
    );
  }

  /// Rút gọn về một dòng: gộp khoảng trắng, cắt ở [maxBody] ký tự và thêm "…".
  static String shorten(String text) {
    final t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length <= maxBody ? t : '${t.substring(0, maxBody - 1).trimRight()}…';
  }

  void dispose() => _sub.cancel();
}
