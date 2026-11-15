import 'dart:math' as math;

/// Một điểm trên bản đồ. GeoJSON phía server dùng (kinh độ, vĩ độ); app luôn dùng cặp này.
class LatLon {
  const LatLon(this.latitude, this.longitude);
  final double latitude;
  final double longitude;

  /// Khoảng cách (mét) theo công thức haversine.
  double distanceTo(LatLon o) {
    const r = 6371000.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(o.latitude - latitude);
    final dLng = rad(o.longitude - longitude);
    final a = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(latitude)) * math.cos(rad(o.latitude)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  @override
  bool operator ==(Object other) => other is LatLon && other.latitude == latitude && other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}
