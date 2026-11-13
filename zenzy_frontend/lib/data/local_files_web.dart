import 'package:web/web.dart' as web;

const _ns = 'zenzy-file:';

Future<String?> readLocal(String name) async => web.window.localStorage.getItem('$_ns$name');

Future<void> writeLocal(String name, String text) async {
  // Ném lỗi khi vượt hạn mức localStorage (~5 MB); nơi gọi bỏ qua lỗi ghi bộ nhớ đệm.
  web.window.localStorage.setItem('$_ns$name', text);
}

Future<void> clearLocal(String prefix) async {
  final store = web.window.localStorage;
  final keys = [for (var i = 0; i < store.length; i++) store.key(i)!];
  for (final k in keys) {
    if (k.startsWith('$_ns$prefix')) store.removeItem(k);
  }
}
