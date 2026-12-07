import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/models.dart';
import '../../../models/lat_lon.dart';
import '../../../ui/design/bottom_nav.dart' show ZTab;
import '../../../ui/nav.dart';

/// Đặt bởi Tìm kiếm / chi tiết: bản đồ căn vào điểm này khi hiện lại (UC-04 bước 4).
final mapFocus = ValueNotifier<LatLon?>(null);

/// Mở bản đồ và căn vào [p].
void showOnMap(LatLon p) {
  mapFocus.value = p;
  Nav.tab(ZTab.map);
}

/// Cho màn bản đồ ở [context]: lấy điểm cần căn tới (và xoá nó), nhưng chỉ khi màn này đang hiện trên cùng.
/// Màn bản đồ cũ còn nằm dưới Tìm kiếm / chi tiết phải để yên, vì [showOnMap] mở một màn bản đồ mới và màn mới
/// mới là màn căn camera; nếu màn cũ lấy mất điểm thì bản đồ mới không di chuyển.
LatLon? takeMapFocus(BuildContext context) {
  final p = mapFocus.value;
  if (p == null || ModalRoute.isCurrentOf(context) == false) return null;
  mapFocus.value = null;
  return p;
}

String eventIcon(Event e) => switch (e.type) {
      'SPORTS' => 'flow/basketball',
      'STUDY' => 's10/calendar',
      _ => e.isLive ? 'flow/pin_fire' : 's03/calendar_check',
    };

/// Chỉ đường tới [p] bằng app bản đồ của máy; không có app nào (hoặc trên web, nơi không hiểu `geo:`) thì mở Google Maps.
Future<void> openDirections(LatLon p) async {
  final at = '${p.latitude},${p.longitude}';
  if (!kIsWeb) {
    try {
      if (await launchUrl(Uri.parse('geo:$at?q=$at'))) return;
    } catch (_) {}
  }
  await launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$at'), mode: LaunchMode.externalApplication);
}

LatLon eventAt(Event e) => LatLon(e.latitude, e.longitude);
