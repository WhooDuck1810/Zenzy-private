import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:web/web.dart' as web;

Future<Uint8List> compressImage(XFile file, {int maxBytes = 480 * 1024}) async {
  final source = await file.readAsBytes();
  final web.ImageBitmap bitmap;
  try {
    bitmap = await web.window.createImageBitmap(web.Blob([source.toJS].toJS)).toDart;
  } catch (_) {
    throw Exception('Could not read the image');
  }
  var quality = 85;
  var side = 1600;
  while (true) {
    final k = math.min(1.0, side / math.max(bitmap.width, bitmap.height));
    final w = math.max(1, (bitmap.width * k).round());
    final h = math.max(1, (bitmap.height * k).round());
    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    // Nền trắng cho ảnh PNG trong suốt (JPEG không có kênh alpha).
    ctx.fillStyle = '#ffffff'.toJS;
    ctx.fillRect(0, 0, w, h);
    ctx.drawImage(bitmap, 0, 0, w, h);
    final done = Completer<web.Blob?>();
    canvas.toBlob((web.Blob? b) { done.complete(b); }.toJS, 'image/jpeg', (quality / 100).toJS);
    final blob = await done.future;
    if (blob == null) throw Exception('Could not read the image');
    if (blob.size <= maxBytes || side < 300) {
      bitmap.close();
      return (await blob.arrayBuffer().toDart).toDart.asUint8List();
    }
    if (quality > 45) {
      quality -= 10;
    } else {
      side = (side * 0.8).round();
    }
  }
}
