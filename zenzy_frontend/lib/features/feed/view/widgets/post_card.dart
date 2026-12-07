import 'package:flutter/widgets.dart';

import '../../../../data/api.dart' show ApiException;
import '../../../../data/models.dart';
import '../../../../data/session.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/i18n.dart';
import '../../../../ui/nav.dart';
import '../../../map/view/map_helpers.dart' show showOnMap;
import '../../../map/view/widgets/mini_map.dart';
import '../../../report/view/report_sheet.dart';
import '../../../../ui/time.dart';
import '../../viewmodel/post_actions.dart';

/// Một bài đăng với like, bình luận, lưu và menu của chủ bài / báo cáo.
/// Việc gọi server nằm ở [PostActions]; [onChange] nhận bài sau khi đổi, [onDeleted] khi bài không còn.
class PostCard extends StatelessWidget {
  const PostCard(this.p,
      {super.key, required this.actions, required this.onChange, required this.onDeleted, required this.onOpen, this.full = false});
  final Post p;
  final PostActions actions;
  final ValueChanged<Post> onChange;
  final VoidCallback onDeleted;
  final VoidCallback onOpen;
  final bool full;

  Future<void> _delete() async {
    if (!await showConfirm(tr('Delete this post?'), tr('It will be removed for everyone.'), tr('Delete'))) return;
    if (await actions.delete(p)) {
      onDeleted();
    } else {
      toast(errorText(actions.error!));
    }
  }

  void _menu() {
    showSheet<void>((context, _) => Col([
          if (p.isMine) ...[
            SettingRow(tr('Edit post'), icon: 's11/pencil', onTap: () {
              closeSheet(context);
              Nav.go(PostEditorRoute(id: p.id, text: p.text));
            }),
            SettingRow(tr('Delete post'), icon: 'cshop/trash_2', danger: true, onTap: () {
              closeSheet(context);
              _delete();
            }),
          ] else ...[
            // Bài đã báo cáo rời khỏi bảng tin của người báo cáo ngay.
            SettingRow(tr('Report post'), icon: 's05/eye_off', danger: true, onTap: () {
              closeSheet(context);
              showReport('POST', p.id, onReported: onDeleted);
            }),
            if (p.author != null)
              SettingRow(tr('View profile'), icon: 's03/user', onTap: () {
                closeSheet(context);
                Nav.go(ProfileRoute(p.author!.id));
              }),
          ],
        ], fill: true));
  }

  /// "Đi cùng": mở chat với người đăng, có sẵn lời nhắn (người dùng tự bấm gửi). Chỉ chat được với bạn bè, nên với
  /// người lạ thì mở trang cá nhân để kết bạn trước.
  Future<void> _goTogether(PublicUser author, String place) async {
    try {
      final c = await app.chat.openDirect(author.id);
      Nav.go(ConversationRoute(c.id, author.displayName,
          otherUserId: author.id, draft: tr('Can I join you at {place}?').replaceFirst('{place}', place)));
    } on ApiException catch (e) {
      if (e.code == 'NOT_FRIENDS') {
        toast(tr('Add this person as a friend first, then you can go together.'));
        Nav.go(ProfileRoute(author.id));
      } else {
        toast(errorText(e));
      }
    } catch (e) {
      toast(errorText(e));
    }
  }

  /// Thẻ nơi check-in: tên nơi, khoảng cách, bấm để xem trên bản đồ, và nút "Đi cùng".
  Widget _place(String place) {
    final at = p.latitude != null && p.longitude != null ? LatLon(p.latitude!, p.longitude!) : null;
    final author = p.author;
    final card = Bx(
      w: double.infinity,
      minH: 56,
      r: 14,
      bg: Z.lavender,
      pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: at == null ? null : () => showOnMap(at),
      child: Rw([
        const Bx(w: 36, h: 36, r: 11, bg: Z.white, align: Alignment.center, child: Svg('s09/map_pin', tint: Z.coral)),
        Expanded(
          child: Col([
            T(place, 13, Z.navy, w: semiBold, maxLines: 1),
            if (at != null) T('${Time.distance(at.distanceTo(app.center))} · ${tr('View on map')}', 12, Z.purple, maxLines: 1),
          ], gap: 2),
        ),
        if (!p.isMine && author != null) Pill(tr('Go together'), () => _goTogether(author, place), filled: false),
      ], gap: 10, fill: true),
    );
    // Bản đồ thu nhỏ chỉ ở trang bài viết: trong bảng tin, mỗi bài một bản đồ thì quá nặng.
    return full && at != null ? Col([MiniMap(at), card], gap: 8, fill: true) : card;
  }

  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        r: 16,
        bg: Z.white,
        border: Z.line,
        shadow: zShadow(softShadow, 6, 2),
        pad: const EdgeInsets.all(16),
        child: Col([
          Rw([
            Avatar(p.author, 40, onTap: p.author == null ? null : () => Nav.go(ProfileRoute(p.author!.id))),
            Expanded(
              child: Col([
                T(p.author?.displayName ?? '', 14, Z.navy, w: bold),
                T(Time.ago(p.createdAt), 12, Z.purple),
              ], gap: 2),
            ),
            Semantics(button: true, label: tr('More'), child: Bx(w: 44, h: 44, align: Alignment.center, onTap: _menu, child: const Svg('s10/ellipsis'))),
          ], gap: 10, fill: true),
          if (p.text.trim().isNotEmpty) Bx(onTap: onOpen, child: T(p.text, 14, Z.navy, lh: 20 / 14, maxLines: full ? null : 8)),
          if (p.photoUrls.length == 1)
            Bx(onTap: onOpen, child: NetImage(p.photoUrls.first, w: double.infinity, h: 220, r: 12))
          else if (p.photoUrls.isNotEmpty)
            for (var i = 0; i < p.photoUrls.length; i += 2)
              Rw([
                for (final u in p.photoUrls.skip(i).take(2))
                  Expanded(child: AspectRatio(aspectRatio: 1, child: Bx(onTap: onOpen, child: NetImage(u, r: 12)))),
                if (p.photoUrls.length - i == 1) const Expanded(child: SizedBox()),
              ], gap: 6, fill: true),
          if ((p.placeName ?? '').trim().isNotEmpty) _place(p.placeName!.trim()),
          Rw([
            Bx(
              minH: 44,
              pad: const EdgeInsets.only(right: 12),
              onTap: () async {
                if (!await actions.toggleLike(p, onChange)) toast(errorText(actions.error!));
              },
              child: Rw([
                // Trái tim nảy nhẹ mỗi khi thích / bỏ thích.
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  reverseDuration: Duration.zero,
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, a) => ScaleTransition(scale: Tween(begin: 0.4, end: 1.0).animate(a), child: child),
                  child: Svg(p.likedByMe ? 's10/heart_filled' : 's10/heart', key: ValueKey(p.likedByMe), tint: p.likedByMe ? Z.coral : null),
                ),
                T('${p.likeCount}', 13, p.likedByMe ? Z.coral : Z.purple, w: semiBold),
              ], gap: 6),
            ),
            Bx(
              minH: 44,
              pad: const EdgeInsets.only(right: 12),
              onTap: onOpen,
              child: Rw([const Svg('s10/message_circle'), T('${p.commentCount}', 13, Z.purple, w: semiBold)], gap: 6),
            ),
            const Spacer(),
            Semantics(
              button: true,
              label: tr('Save'),
              child: Bx(
                w: 44,
                h: 44,
                align: Alignment.center,
                onTap: () async {
                  final on = !p.savedByMe;
                  toast(await actions.toggleSave(p, onChange) ? tr(on ? 'Saved' : 'Removed from saved') : errorText(actions.error!));
                },
                child: Svg('s10/bookmark', tint: p.savedByMe ? Z.coral : null),
              ),
            ),
          ], gap: 4, fill: true),
        ], gap: 12, fill: true),
      );
}
