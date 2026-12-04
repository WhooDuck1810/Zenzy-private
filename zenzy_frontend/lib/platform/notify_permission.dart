/// Trạng thái quyền hiện thông báo của hệ điều hành / trình duyệt.
enum NotifyPermission {
  /// Đã cho phép.
  granted,

  /// Chưa hỏi (hoặc hỏi lại được).
  notAsked,

  /// Đã từ chối; chỉ bật lại được trong Cài đặt của máy / trình duyệt.
  denied,

  /// Nền tảng không hỗ trợ (ví dụ trình duyệt không có Notification API).
  unsupported,
}

/// Kênh thông báo Android; server gửi FCM vào cùng kênh này (`PUSH_CHANNEL_ID` ở backend).
const pushChannelId = 'zenzy_alerts';
