import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/config/env.dart';
import '../data/session.dart';
import 'design/design.dart';

/// Một widget có giữa cạnh đáy đặt đúng vào [at] trên bản đồ.
class GeoPin {
  const GeoPin(this.key, this.at, this.child);
  final String key;
  final LatLon at;
  final Widget child;
}

/// Điều khiển camera của [GeoMap] từ bên ngoài (kết quả tìm kiếm, "vị trí của tôi").
class MapCamera extends ChangeNotifier {
  (LatLon, double)? _target;
  void moveTo(LatLon p, [double zoom = 16]) {
    _target = (p, zoom);
    notifyListeners();
  }

  /// Đưa camera về vị trí của người dùng.
  void followMe() {
    final p = app.position.value;
    if (p != null) moveTo(p, 16);
  }
}

/// Web Mercator: toạ độ → pixel thế giới (ô 512px như MapLibre) ở mức [zoom].
Offset _project(double lat, double lng, double zoom) {
  final world = 512 * math.pow(2, zoom).toDouble();
  final x = (lng + 180) / 360 * world;
  final s = math.sin(lat * math.pi / 180).clamp(-0.9999, 0.9999);
  final y = (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * world;
  return Offset(x, y);
}

/// Trường nhìn dọc của camera MapLibre (như Mapbox GL: 36,87°).
const _fovY = 0.6435011087932844;

/// Vị trí trên màn hình (so với tâm, cùng đơn vị với [offset]) của một điểm trên mặt đất cách tâm bản đồ [offset]
/// pixel thế giới, khi bản đồ nghiêng [pitchDeg] độ và xoay [bearingDeg] độ; [height] là chiều cao khung bản đồ.
/// Camera phối cảnh giống MapLibre: tâm bản đồ luôn ở giữa màn hình, càng xa camera điểm càng co lại về đường chân trời.
/// Trả về null khi điểm nằm sau lưng camera. Không nghiêng, không xoay thì trả lại đúng [offset].
Offset? projectOnTiltedMap(Offset offset, {required double height, double pitchDeg = 0, double bearingDeg = 0}) {
  final b = bearingDeg * math.pi / 180;
  // Xoay theo hướng bản đồ: hướng camera nhìn luôn là phía trên màn hình.
  final x = offset.dx * math.cos(b) + offset.dy * math.sin(b);
  final y = -offset.dx * math.sin(b) + offset.dy * math.cos(b);
  final t = pitchDeg * math.pi / 180;
  if (t.abs() < 1e-6) return Offset(x, y);
  final d = 0.5 * height / math.tan(_fovY / 2); // camera cách tâm bản đồ d pixel
  final depth = d - y * math.sin(t);
  if (depth < d * 0.05) return null;
  final k = d / depth;
  return Offset(x * k, y * math.cos(t) * k);
}

/// Bản đồ MapLibre kéo/zoom được (tile OpenFreeMap, không cần API key), có các [pins] widget gắn theo
/// toạ độ. [onIdle] được gọi với tâm bản đồ mỗi khi camera dừng, để màn hình tải lại những gì xung quanh.
class GeoMap extends StatefulWidget {
  const GeoMap({
    super.key,
    required this.pins,
    required this.start,
    this.camera,
    this.showMyLocation = false,
    this.attributionBottom = 96,
    this.zoom = 15,
    this.onIdle,
  });
  final List<GeoPin> pins;
  final LatLon start;
  final MapCamera? camera;
  final bool showMyLocation;

  /// Khoảng cách từ đáy tới nút attribution (px thiết kế), để không bị thẻ/nav che.
  final double attributionBottom;
  final double zoom;
  final ValueChanged<LatLon>? onIdle;

  @override
  State<GeoMap> createState() => _GeoMapState();
}

class _GeoMapState extends State<GeoMap> {
  late CameraPosition _start = CameraPosition(target: LatLng(widget.start.latitude, widget.start.longitude), zoom: widget.zoom);
  late final _camera = ValueNotifier<CameraPosition>(_start);
  MapLibreMapController? _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    widget.camera?.addListener(_moveCamera);
  }

  @override
  void didUpdateWidget(GeoMap old) {
    super.didUpdateWidget(old);
    if (old.camera != widget.camera) {
      old.camera?.removeListener(_moveCamera);
      widget.camera?.addListener(_moveCamera);
    }
  }

  @override
  void dispose() {
    widget.camera?.removeListener(_moveCamera);
    _camera.dispose();
    super.dispose();
  }

  void _moveCamera() {
    final t = widget.camera?._target;
    final c = _controller;
    if (t == null || c == null || !_ready) return;
    widget.camera!._target = null;
    c.animateCamera(CameraUpdate.newLatLngZoom(LatLng(t.$1.latitude, t.$1.longitude), t.$2), duration: const Duration(milliseconds: 600));
  }

  @override
  Widget build(BuildContext context) {
    final scale = DesignScale.of(context).scale;
    return LayoutBuilder(builder: (context, box) {
      final center = Offset(box.maxWidth / 2, box.maxHeight / 2);
      return ClipRect(
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fill(
            child: Unscaled(
              child: MapLibreMap(
                styleString: Env.mapStyle,
                initialCameraPosition: _start,
                trackCameraPosition: true,
                onMapCreated: (c) => _controller = c,
                onStyleLoadedCallback: () {
                  _ready = true;
                  _moveCamera();
                },
                onCameraMove: (p) => _camera.value = p,
                onCameraIdle: () {
                  final p = _controller?.cameraPosition;
                  if (p == null) return;
                  _camera.value = p;
                  _start = p;
                  widget.onIdle?.call(LatLon(p.target.latitude, p.target.longitude));
                },
                rotateGesturesEnabled: false,
                // Nghiêng 3D bằng hai ngón: ghim được chiếu theo phối cảnh (xem [projectOnTiltedMap]).
                tiltGesturesEnabled: true,
                compassEnabled: false,
                logoEnabled: false,
                myLocationEnabled: widget.showMyLocation,
                myLocationRenderMode: widget.showMyLocation ? MyLocationRenderMode.compass : MyLocationRenderMode.normal,
                attributionButtonPosition: AttributionButtonPosition.bottomLeft,
                attributionButtonMargins: math.Point(12 * scale, widget.attributionBottom * scale),
              ),
            ),
          ),
          ValueListenableBuilder<CameraPosition>(
            valueListenable: _camera,
            builder: (context, camera, _) {
              final origin = _project(camera.target.latitude, camera.target.longitude, camera.zoom);
              // Ghim là widget Flutter vẽ đè lên bản đồ: khi bản đồ nghiêng (kéo hai ngón xuống) phải chiếu theo phối
              // cảnh như MapLibre, nếu không ghim sẽ lơ lửng phía trên vị trí thật.
              final height = box.maxHeight * scale;
              return Stack(clipBehavior: Clip.none, children: [
                for (final pin in widget.pins)
                  if (projectOnTiltedMap(_project(pin.at.latitude, pin.at.longitude, camera.zoom) - origin,
                          height: height, pitchDeg: camera.tilt, bearingDeg: camera.bearing)
                      case final o?)
                    () {
                      final p = center + o / scale;
                      return Positioned(
                        key: ValueKey(pin.key),
                        left: p.dx,
                        top: p.dy,
                        child: FractionalTranslation(translation: const Offset(-0.5, -1), child: pin.child),
                      );
                    }(),
              ]);
            },
          ),
        ]),
      );
    });
  }
}
