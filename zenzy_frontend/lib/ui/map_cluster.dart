import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../models/lat_lon.dart';

/// Web Mercator: toạ độ → pixel thế giới (ô 512px như MapLibre) ở mức [zoom].
Offset projectWorld(double lat, double lng, double zoom) {
  final world = 512 * math.pow(2, zoom).toDouble();
  final x = (lng + 180) / 360 * world;
  final s = math.sin(lat * math.pi / 180).clamp(-0.9999, 0.9999);
  final y = (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * world;
  return Offset(x, y);
}

/// Từ mức zoom này trở lên không gom nhóm nữa: ghim đã đủ xa nhau, và bấm vào một nhóm luôn tách được nó.
const clusterMaxZoom = 17.0;

/// Một nhóm ghim gần nhau trên màn hình; [members] có một phần tử thì là ghim đứng riêng.
class Cluster<T> {
  Cluster(this.members, this.at, [this.shift = Offset.zero]);
  final List<T> members;

  /// Tâm của nhóm (trung bình toạ độ các ghim); với ghim được xếp vòng ([shift] khác 0) là tâm của vòng.
  final LatLon at;

  /// Độ dời trên màn hình (pixel) của một ghim đứng riêng nằm trùng chỗ với ghim khác, để không che nhau.
  final Offset shift;
  bool get single => members.length == 1;
}

/// Gom các ghim cách nhau dưới [radius] pixel màn hình ở mức [zoom] (pixel thế giới, tức pixel logic của bản đồ).
///
/// Tham lam như Supercluster: lần lượt theo thứ tự [items], mỗi ghim chưa thuộc nhóm nào lấy hết các ghim chưa
/// thuộc nhóm nằm trong bán kính quanh nó. Nhờ vậy kết quả ổn định khi danh sách không đổi. Ghim có
/// [keepApart] trả true (ví dụ ghim đang được chọn) luôn đứng riêng. Từ [clusterMaxZoom] trở lên không gom nữa;
/// khi đó các ghim gần như trùng chỗ (cùng một toà nhà) được xếp quanh một vòng tròn nhỏ ([Cluster.shift]).
/// Dùng lưới ô vuông cạnh [radius] nên chạy nhanh với vài nghìn ghim.
List<Cluster<T>> clusterPoints<T>(
  List<T> items,
  LatLon Function(T) at, {
  required double zoom,
  required double radius,
  bool Function(T)? keepApart,
}) {
  if (radius <= 0) return [for (final i in items) Cluster([i], at(i))];
  if (zoom >= clusterMaxZoom) return _spread(items, at, zoom: zoom, radius: radius);
  return _group(items, at, zoom: zoom, radius: radius, keepApart: keepApart);
}

/// Tách các ghim gần như trùng chỗ (dưới nửa [radius]) ra một vòng tròn bán kính 0,6 [radius] quanh tâm của chúng.
List<Cluster<T>> _spread<T>(List<T> items, LatLon Function(T) at, {required double zoom, required double radius}) => [
      for (final g in _group(items, at, zoom: zoom, radius: radius / 2))
        for (var k = 0; k < g.members.length; k++)
          g.single
              ? g
              // Đặt ở tâm nhóm rồi dời ra vòng tròn: khoảng dời tính bằng pixel nên không đổi khi zoom thêm.
              : Cluster([g.members[k]], g.at, Offset.fromDirection(-math.pi / 2 + 2 * math.pi * k / g.members.length, radius * 0.6)),
    ];

List<Cluster<T>> _group<T>(List<T> items, LatLon Function(T) at, {required double zoom, required double radius, bool Function(T)? keepApart}) {
  // Mỗi nút là một nhóm đang hình thành: các chỉ số ghim, tâm (pixel thế giới) và có được gộp hay không.
  var nodes = [
    for (var i = 0; i < items.length; i++)
      (members: [i], pos: projectWorld(at(items[i]).latitude, at(items[i]).longitude, zoom), apart: keepApart?.call(items[i]) ?? false),
  ];
  // Gộp xong một lượt, tâm mới của hai nhóm vẫn có thể gần nhau hơn [radius] (vòng tròn chồng lên nhau),
  // nên gộp tiếp các nhóm cho tới khi không còn gì để gộp.
  while (true) {
    final next = _mergeOnce(nodes, radius);
    if (next.length == nodes.length) break;
    nodes = next;
  }
  return [
    for (final n in nodes)
      () {
        final members = [...n.members]..sort();
        var lat = 0.0, lng = 0.0;
        for (final m in members) {
          lat += at(items[m]).latitude;
          lng += at(items[m]).longitude;
        }
        return Cluster([for (final m in members) items[m]], LatLon(lat / members.length, lng / members.length));
      }(),
  ];
}

typedef _Node = ({List<int> members, Offset pos, bool apart});

/// Một lượt gộp tham lam: mỗi nút chưa dùng lấy hết các nút chưa dùng cách nó dưới [radius]; tâm mới là trung bình
/// có trọng số (theo số ghim) của các nút được gộp.
List<_Node> _mergeOnce(List<_Node> nodes, double radius) {
  final grid = <(int, int), List<int>>{};
  (int, int) cell(Offset p) => ((p.dx / radius).floor(), (p.dy / radius).floor());
  for (var i = 0; i < nodes.length; i++) {
    if (!nodes[i].apart) grid.putIfAbsent(cell(nodes[i].pos), () => []).add(i);
  }
  final taken = List.filled(nodes.length, false);
  final out = <_Node>[];
  for (var i = 0; i < nodes.length; i++) {
    if (taken[i]) continue;
    taken[i] = true;
    final n = nodes[i];
    if (n.apart) {
      out.add(n);
      continue;
    }
    final members = [...n.members];
    var sum = n.pos * n.members.length.toDouble();
    final (cx, cy) = cell(n.pos);
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        for (final j in grid[(cx + dx, cy + dy)] ?? const <int>[]) {
          if (!taken[j] && (nodes[j].pos - n.pos).distance < radius) {
            taken[j] = true;
            members.addAll(nodes[j].members);
            sum += nodes[j].pos * nodes[j].members.length.toDouble();
          }
        }
      }
    }
    out.add((members: members, pos: sum / members.length.toDouble(), apart: false));
  }
  return out;
}

/// Mức zoom để các [points] của một nhóm vừa trong khung [width]×[height] pixel (đã trừ lề), tức là bấm vào nhóm
/// thì phóng tới đó. Ít nhất [current] + 1 để lần bấm nào cũng tiến gần hơn, nhiều nhất [clusterMaxZoom] để
/// nhóm chắc chắn tách ra (kể cả các ghim trùng toạ độ).
double zoomToFit(List<LatLon> points, {required double width, required double height, required double current}) {
  var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
  for (final p in points) {
    final w = projectWorld(p.latitude, p.longitude, 0);
    minX = math.min(minX, w.dx);
    maxX = math.max(maxX, w.dx);
    minY = math.min(minY, w.dy);
    maxY = math.max(maxY, w.dy);
  }
  final spanX = maxX - minX, spanY = maxY - minY;
  var z = clusterMaxZoom;
  if (spanX > 0) z = math.min(z, math.log(width / spanX) / math.ln2);
  if (spanY > 0) z = math.min(z, math.log(height / spanY) / math.ln2);
  return z.clamp(math.min(current + 1, clusterMaxZoom), clusterMaxZoom).toDouble();
}
