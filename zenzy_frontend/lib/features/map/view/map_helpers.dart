import 'package:flutter/foundation.dart';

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

String eventIcon(Event e) => switch (e.type) {
      'SPORTS' => 'flow/basketball',
      'STUDY' => 's10/calendar',
      _ => e.isLive ? 'flow/pin_fire' : 's03/calendar_check',
    };

LatLon eventAt(Event e) => LatLon(e.latitude, e.longitude);
