
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

import '../data/session.dart';
import '../platform/image_compress.dart';
import 'components.dart';
import 'design/bottom_nav.dart';
import 'design/design.dart';
import 'nav.dart';
import 'state.dart';

/// Màn có tab: nội dung phía trên thanh điều hướng Figma. Nút "+" mở bảng Tạo.
class TabScaffold extends StatelessWidget {
  const TabScaffold(this.tab, this.children, {super.key, this.overlay = const []});
  final ZTab? tab;
  final List<Widget> children;
  final List<Widget> overlay;

  @override
  Widget build(BuildContext context) => Screen(
        child: Stack(children: [
          Col([
            Expanded(child: Col(children, fill: true, max: true)),
            ZenzyBottomNav(tab, onTab: Nav.tab, onAdd: showCreateChooser),
          ], fill: true, max: true),
          ...overlay,
        ]),
      );
}

/// Bảng sau nút "+": Live Pin, sự kiện có lịch, bài đăng, cửa hàng.
void showCreateChooser() {
  final items = [
    ('flow/pin_fire', 'Live Pin', 'Happening now, nearby people can join', const EventEditorRoute(live: true)),
    ('s09/calendar_plus', 'Scheduled event', 'Pick a date, time and place', const EventEditorRoute(live: false)),
    ('s11/pencil', 'Post', 'Share with your community feed', const PostEditorRoute()),
    ('shop/store', 'Shop', 'List your shop and flash deals', const ShopEditorRoute()),
  ];
  showSheet<void>((context, _) => Col([
        const T('Create', 20, Z.navy, w: extraBold),
        for (final (icon, title, sub, route) in items)
          Bx(
            w: double.infinity,
            minH: 64,
            r: 16,
            bg: Z.white,
            border: Z.line,
            pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            onTap: () {
              closeSheet(context);
              Nav.go(route);
            },
            child: Rw([
              Bx(w: 40, h: 40, r: 12, bg: Z.lavender, align: Alignment.center, child: Svg(icon, w: 20, h: 20, tint: Z.coral)),
              Expanded(child: Col([T(title, 15, Z.navy, w: bold), T(sub, 12, Z.secondary)], gap: 2)),
            ], gap: 12, fill: true),
          ),
      ], gap: 14, fill: true));
}

/// Viên "Ghost mode on" trên bản đồ và màn Nearby (US-07: chỉ báo rõ ràng).
class GhostIndicator extends StatelessWidget {
  const GhostIndicator({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: app.privacy,
        builder: (context, p, _) => !p.ghostMode
            ? const SizedBox.shrink()
            : const Bx(
                r: 100,
                bg: Z.purple,
                pad: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Rw([Svg('s05/ghost', tint: Z.white), T('Ghost mode on', 12, Z.white, w: bold)], gap: 6),
              ),
      );
}

/// Banner offline cho dữ liệu đang hiển thị, hoặc khi lần gọi API gần nhất mất mạng.
class OfflineAware extends StatelessWidget {
  const OfflineAware(this.offline, this.onRetry, {super.key});
  final bool offline;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) =>
      Watch([app.offline], builder: (_) => OfflineBanner(offline || app.offline.value, onRetry: onRetry));
}

// ---- ảnh (spec 3.2: nén còn tối đa 500 KB trước khi tải lên) -----------------------------------

/// Một ảnh đã tải lên cùng bản thu nhỏ của nó ([thumbUrl] null khi không tạo được).
typedef UploadedPhoto = ({String url, String? thumbUrl});

/// Như [pickAndUpload], cho ảnh bìa cửa hàng và ảnh sự kiện: tải thêm một bản nhỏ (khoảng 200 px, vài chục KB) để ghim
/// trên bản đồ không phải tải ảnh lớn.
Future<UploadedPhoto?> pickAndUploadCover(String purpose, {void Function(String)? onError}) async {
  try {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    final url = await app.api.upload(purpose, await compressImage(file));
    String? thumb;
    try {
      thumb = await app.api.upload(purpose, await compressImage(file, side: 240));
    } catch (_) {
      // Thiếu bản nhỏ thì ghim dùng ảnh lớn.
    }
    return (url: url, thumbUrl: thumb);
  } catch (e) {
    (onError ?? toast)(errorText(e));
    return null;
  }
}

/// Mở thư viện ảnh, nén và tải ảnh đã chọn lên; trả về URL hoặc null nếu người dùng huỷ.
/// Lỗi được báo qua [onError].
Future<String?> pickAndUpload(String purpose, {void Function(String)? onError}) async {
  try {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    final bytes = await compressImage(file);
    return await app.api.upload(purpose, bytes);
  } catch (e) {
    (onError ?? toast)(errorText(e));
    return null;
  }
}
