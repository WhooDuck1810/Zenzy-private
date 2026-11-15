/// Phần của phiên mà màn chat cần: hội thoại đang mở, để tin nhắn của nó không bật thông báo.
/// Hiện thực thật là `Zenzy` (`lib/data/session.dart`).
abstract interface class ChatSession {
  String? get activeConversation;
  set activeConversation(String? id);
}
