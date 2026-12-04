import 'package:flutter/widgets.dart';

import '../../../ui/components.dart';
import '../../../ui/design/design.dart';

/// Biểu tượng và màu nền theo loại thông báo, dùng chung cho danh sách và banner.
(String, Color) notificationIcon(String type) => switch (type) {
      'CHAT_MESSAGE' => ('s12/message_circle', blush),
      'EVENT_JOIN_REQUEST' || 'EVENT_REQUEST_RESULT' || 'EVENT_UPDATE' => ('s12/calendar', sky),
      'FRIEND_REQUEST' || 'FRIEND_ACCEPTED' => ('s03/users', mint),
      'SHOP_REVIEW' => ('s12/ticket', peach),
      _ => ('s07/shield_check', Z.lavender),
    };

/// Icon trắng gốc của Figma cần tô màu để thấy được trên nền nhạt.
Color? notificationTint(String type) => switch (type) {
      'FRIEND_REQUEST' || 'FRIEND_ACCEPTED' => green,
      'CHAT_MESSAGE' || 'EVENT_JOIN_REQUEST' || 'EVENT_REQUEST_RESULT' || 'EVENT_UPDATE' || 'SHOP_REVIEW' => null,
      _ => Z.purple,
    };

/// Tiêu đề ngắn theo loại (tiếng Anh là khoá dịch, cùng chữ với tiêu đề FCM của server).
String notificationTitle(String type) => switch (type) {
      'FRIEND_REQUEST' => 'Friend request',
      'FRIEND_ACCEPTED' => 'New friend',
      'EVENT_JOIN_REQUEST' => 'Join request',
      'EVENT_REQUEST_RESULT' => 'Event request',
      'EVENT_UPDATE' => 'Event update',
      'CHAT_MESSAGE' => 'New message',
      'SHOP_REVIEW' => 'Shop review',
      'MODERATION' => 'Moderation',
      _ => 'Zenzy',
    };
