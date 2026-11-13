// Kho văn bản nhỏ trên máy (bộ nhớ đệm offline, hàng đợi chat). Android: file trong thư mục
// dữ liệu của app. Web: localStorage của trình duyệt (không có hệ thống file).
//
//   Future<String?> readLocal(String name)            // null nếu chưa có
//   Future<void> writeLocal(String name, String text)
//   Future<void> clearLocal(String prefix)            // xoá mọi mục có tên bắt đầu bằng prefix
export 'local_files_io.dart' if (dart.library.js_interop) 'local_files_web.dart';
