import 'dart:io';

import 'package:path_provider/path_provider.dart';

Directory? _root;

Future<File> _file(String name) async {
  final root = _root ??= await getApplicationSupportDirectory();
  return File('${root.path}/$name');
}

Future<String?> readLocal(String name) async {
  final f = await _file(name);
  return f.existsSync() ? f.readAsString() : null;
}

Future<void> writeLocal(String name, String text) async {
  final f = await _file(name);
  if (!f.parent.existsSync()) f.parent.createSync(recursive: true);
  await f.writeAsString(text);
}

Future<void> clearLocal(String prefix) async {
  final at = prefix.lastIndexOf('/');
  final dir = Directory((await _file(at < 0 ? '' : prefix.substring(0, at))).path);
  if (!dir.existsSync()) return;
  final start = prefix.substring(at + 1);
  for (final f in dir.listSync()) {
    if (f is File && f.uri.pathSegments.last.startsWith(start)) f.deleteSync();
  }
}
