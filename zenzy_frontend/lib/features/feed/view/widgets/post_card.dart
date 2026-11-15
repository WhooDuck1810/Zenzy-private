import 'package:flutter/widgets.dart';

import '../../../../data/models.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/i18n.dart';
import '../../../../ui/nav.dart';
import '../../../../ui/screens/shop_screens.dart' show showReport;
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
                Rw([
                  T(Time.ago(p.createdAt), 11, Z.purple),
                  if ((p.placeName ?? '').trim().isNotEmpty) ...[const Svg('s10/dot'), Flexible(child: T(p.placeName!, 11, Z.coral, w: semiBold, maxLines: 1))],
                ], gap: 6),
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
          Rw([
            Bx(
              minH: 44,
              pad: const EdgeInsets.only(right: 12),
              onTap: () async {
                if (!await actions.toggleLike(p, onChange)) toast(errorText(actions.error!));
              },
              child: Rw([
                Svg('s10/heart_off', tint: p.likedByMe ? Z.coral : null),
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
