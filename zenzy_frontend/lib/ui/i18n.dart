import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'strings_vi.dart';

/// Giao diện tiếng Anh và tiếng Việt (NFR-19). Mọi chữ vẽ qua `T()` và mọi placeholder đều qua [tr],
/// nên chuỗi tiếng Anh là khoá. Mặc định theo ngôn ngữ thiết bị, đổi được trong Cài đặt.
class I18n extends ChangeNotifier {
  I18n._();
  static final instance = I18n._();

  bool vietnamese = WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'vi';

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final lang = p.getString('language');
      if (lang != null) vietnamese = lang == 'vi';
    } catch (_) {}
  }

  Future<void> set(bool vi) async {
    vietnamese = vi;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('language', vi ? 'vi' : 'en');
    } catch (_) {}
  }

  /// Gọi trong build để widget dựng lại khi đổi ngôn ngữ.
  static void watch(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LanguageScope>();
}

/// Đặt ở gốc cây widget: mọi widget đã [I18n.watch] dựng lại khi đổi ngôn ngữ.
class LanguageScope extends InheritedNotifier<I18n> {
  LanguageScope({super.key, required super.child}) : super(notifier: I18n.instance);
}

String tr(String text) => I18n.instance.vietnamese ? (viStrings[text] ?? text) : text;

/// Thông báo cho mã lỗi của API; không có thì dùng câu tiếng Anh server gửi về.
String trError(String code, String message) {
  final en = apiErrorMessages[code];
  if (en == null) return I18n.instance.vietnamese ? (viStrings[message] ?? message) : message;
  return tr(en);
}
