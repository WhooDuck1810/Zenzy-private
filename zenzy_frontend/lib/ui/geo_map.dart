import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/config/env.dart';
import '../data/session.dart';
import 'design/design.dart';
import 'map_cluster.dart';

/// Một widget có giữa cạnh đáy đặt đúng vào [at] trên bản đồ.
class GeoPin {
  const GeoPin(this.key, this.at, this.child, {this.color, this.clusters = true});
  final String key;
  final LatLon at;
  final Widget child;

  /// Màu của loại ghim (bạn bè, sự kiện, cửa hàng), để vòng tròn của nhóm cho biết trong đó có gì.
  final Color? color;

  /// false: ghim luôn đứng riêng, không bị gom vào nhóm (ví dụ ghim đang được chọn).
  final bool clusters;
}

/// Vẽ một nhóm ghim gần nhau; [zoomIn] phóng bản đồ tới nhóm để tách nó ra.
typedef GeoClusterBuilder = Widget Function(List<GeoPin> members, VoidCallback zoomIn);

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

const _project = projectWorld;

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
/// Có [clusterBuilder] thì các ghim cách nhau dưới [clusterRadius] (px thiết kế) được gom thành một nhóm; bấm vào
/// nhóm thì phóng tới đó (xem [clusterPoints], [zoomToFit]).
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
    this.clusterBuilder,
    this.clusterRadius = 52,
    this.interactive = true,
  });
  final List<GeoPin> pins;
  final LatLon start;
  final MapCamera? camera;
  final bool showMyLocation;

  /// Khoảng cách từ đáy tới nút attribution (px thiết kế), để không bị thẻ/nav che.
  final double attributionBottom;
  final double zoom;
  final ValueChanged<LatLon>? onIdle;
  final GeoClusterBuilder? clusterBuilder;
  final double clusterRadius;

  /// false: bản đồ đứng yên, không kéo hay phóng được (bản đồ thu nhỏ).
  final bool interactive;

  @override
  State<GeoMap> createState() => _GeoMapState();
}

class _GeoMapState extends State<GeoMap> {
  late CameraPosition _start = CameraPosition(target: LatLng(widget.start.latitude, widget.start.longitude), zoom: widget.zoom);
  late final _camera = ValueNotifier<CameraPosition>(_start);
  MapLibreMapController? _controller;
  bool _ready = false;

  // Kết quả gom nhóm gần nhất: chỉ tính lại khi danh sách ghim hoặc nấc zoom đổi, không phải mỗi khung hình khi kéo.
  List<GeoPin>? _clusteredPins;
  double? _clusteredZoom, _clusteredRadius;
  List<Cluster<GeoPin>> _clusters = const [];

  List<Cluster<GeoPin>> _clustersAt(double zoom, double radius) {
    if (widget.clusterBuilder == null) return [for (final p in widget.pins) Cluster([p], p.at)];
    // Nấc 0,25 zoom: nhóm tách/gộp theo từng bước khi chụm ngón tay, không nhấp nháy liên tục.
    final z = (zoom * 4).floorToDouble() / 4;
    if (!identical(_clusteredPins, widget.pins) || _clusteredZoom != z || _clusteredRadius != radius) {
      _clusteredPins = widget.pins;
      _clusteredZoom = z;
      _clusteredRadius = radius;
      _clusters = clusterPoints<GeoPin>(widget.pins, (p) => p.at, zoom: z, radius: radius, keepApart: (p) => !p.clusters);
    }
    return _clusters;
  }

  /// Bấm vào một nhóm: phóng tới đủ gần để các ghim của nó tách ra.
  void _zoomTo(Cluster<GeoPin> c, Size viewport) {
    final ctl = _controller;
    final cam = ctl?.cameraPosition;
    if (ctl == null || cam == null) return;
    // Chừa lề cho ô tìm kiếm phía trên và thẻ phía dưới.
    final z = zoomToFit([for (final p in c.members) p.at], width: viewport.width * 0.7, height: viewport.height * 0.5, current: cam.zoom);
    ctl.animateCamera(CameraUpdate.newLatLngZoom(LatLng(c.at.latitude, c.at.longitude), z), duration: const Duration(milliseconds: 500));
  }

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
                  if (mounted) setState(() {});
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
                tiltGesturesEnabled: widget.interactive,
                scrollGesturesEnabled: widget.interactive,
                zoomGesturesEnabled: widget.interactive,
                doubleClickZoomEnabled: widget.interactive,
                compassEnabled: false,
                logoEnabled: false,
                myLocationEnabled: widget.showMyLocation,
                myLocationRenderMode: widget.showMyLocation ? MyLocationRenderMode.compass : MyLocationRenderMode.normal,
                attributionButtonPosition: AttributionButtonPosition.bottomLeft,
                attributionButtonMargins: math.Point(12 * scale, widget.attributionBottom * scale),
              ),
            ),
          ),
          Positioned.fill(child: IgnorePointer(child: MapSkeleton(visible: !_ready))),
          ValueListenableBuilder<CameraPosition>(
            valueListenable: _camera,
            builder: (context, camera, _) {
              final origin = _project(camera.target.latitude, camera.target.longitude, camera.zoom);
              // Ghim là widget Flutter vẽ đè lên bản đồ: khi bản đồ nghiêng (kéo hai ngón xuống) phải chiếu theo phối
              // cảnh như MapLibre, nếu không ghim sẽ lơ lửng phía trên vị trí thật.
              final height = box.maxHeight * scale;
              final viewport = Size(box.maxWidth * scale, height);
              return Stack(clipBehavior: Clip.none, children: [
                for (final c in _clustersAt(camera.zoom, widget.clusterRadius * scale))
                  if (projectOnTiltedMap(_project(c.at.latitude, c.at.longitude, camera.zoom) + c.shift - origin,
                          height: height, pitchDeg: camera.tilt, bearingDeg: camera.bearing)
                      case final o?)
                    () {
                      final p = center + o / scale;
                      final pin = c.members.first;
                      return Positioned(
                        key: ValueKey(c.single ? pin.key : 'cluster:${pin.key}'),
                        left: p.dx,
                        top: p.dy,
                        child: FractionalTranslation(
                          translation: const Offset(-0.5, -1),
                          child: c.single ? pin.child : widget.clusterBuilder!(c.members, () => _zoomTo(c, viewport)),
                        ),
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

/// Khung bản đồ giả (khối nhà, đường, sông) hiện trong lúc bản đồ thật đang tải, rồi mờ dần đi (spec 3.3).
class MapSkeleton extends StatefulWidget {
  const MapSkeleton({super.key, required this.visible});
  final bool visible;
  @override
  State<MapSkeleton> createState() => _MapSkeletonState();
}

class _MapSkeletonState extends State<MapSkeleton> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    if (widget.visible) _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _gone
      ? const SizedBox()
      : AnimatedOpacity(
          opacity: widget.visible ? 1 : 0,
          duration: const Duration(milliseconds: 350),
          onEnd: () {
            if (widget.visible) return;
            _pulse.stop();
            setState(() => _gone = true);
          },
          child: CustomPaint(painter: _SkeletonPainter(_pulse), size: Size.infinite),
        );
}

class _SkeletonPainter extends CustomPainter {
  _SkeletonPainter(this.pulse) : super(repaint: pulse);
  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF5F2FA));
    final block = Paint()..color = Color.lerp(const Color(0xFFEAE5F4), const Color(0xFFE0D9EE), pulse.value)!;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.18);
    const w = 92.0, h = 64.0, road = 14.0;
    final reach = size.longestSide;
    for (var y = -reach; y < reach; y += h + road) {
      for (var x = -reach; x < reach; x += w + road) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(8)), block);
      }
    }
    canvas.drawRect(
        Rect.fromLTWH(-reach, size.height * 0.2, reach * 2, 46), Paint()..color = Color.lerp(const Color(0xFFC9E6F6), const Color(0xFFB9DDF2), pulse.value)!);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkeletonPainter old) => false;
}
