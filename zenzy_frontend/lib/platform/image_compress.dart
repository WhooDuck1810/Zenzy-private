// Nén ảnh còn tối đa ~500 KB JPEG trước khi tải lên (spec 3.2).
//   Future<Uint8List> compressImage(XFile file, {int maxBytes, int side})
// Android: flutter_image_compress (native). Web: canvas của trình duyệt.
export 'image_compress_io.dart' if (dart.library.js_interop) 'image_compress_web.dart';
