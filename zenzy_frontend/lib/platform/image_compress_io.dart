import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

Future<Uint8List> compressImage(XFile file, {int maxBytes = 480 * 1024}) async {
  var quality = 85;
  var side = 1600;
  while (true) {
    final out = await FlutterImageCompress.compressWithFile(file.path, minWidth: side, minHeight: side, quality: quality);
    if (out == null) throw Exception('Could not read the image');
    if (out.length <= maxBytes || side < 300) return out;
    if (quality > 45) {
      quality -= 10;
    } else {
      side = (side * 0.8).round();
    }
  }
}
