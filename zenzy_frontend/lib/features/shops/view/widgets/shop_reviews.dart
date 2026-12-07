import 'package:flutter/widgets.dart';

import '../../../../core/state/load_state.dart';
import '../../../../data/models.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/i18n.dart';
import '../../../../ui/nav.dart';
import '../../../../ui/time.dart';
import '../../viewmodel/shop_reviews_view_model.dart';

/// "4.6 ★ · 12" trên thẻ cửa hàng; null khi chưa có đánh giá.
String? ratingLabel(Shop s) => s.ratingAverage == null || s.ratingCount == 0 ? null : '${s.ratingAverage!.toStringAsFixed(1)} ★ · ${s.ratingCount}';

/// Khối Đánh giá ở trang cửa hàng: tóm tắt sao, đánh giá của mình và danh sách.
class ShopReviewsSection extends StatelessWidget {
  const ShopReviewsSection(this.vm, {super.key});
  final ShopReviewsViewModel vm;

  Future<void> _edit([int rating = 0]) async {
    vm.startDraft(rating);
    await showSheet<void>((context, _) => ListenableBuilder(listenable: vm, builder: (context, _) => _ReviewEditor(vm)));
  }

  Future<void> _delete() async {
    if (!await showConfirm(tr('Delete your review?'), tr('Your stars and comment are removed from this shop.'), tr('Delete'))) return;
    if (await vm.delete()) {
      toast(tr('Review deleted'));
    } else if (vm.error != null) {
      toast(errorText(vm.error!));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final p = vm.page;
          if (p == null) {
            return vm.state is Loading ? const SkeletonList(rows: 1) : const SizedBox.shrink();
          }
          final mine = p.mine;
          return Col([
            Rw([
              const Expanded(child: T('Reviews', 18, Z.navy, w: bold)),
              if (p.count > 0) T('${p.count} ${tr(p.count == 1 ? 'review' : 'reviews')}', 11, Z.secondary),
            ], fill: true),
            if (p.count > 0) _Summary(p),
            if (mine != null)
              _ReviewCard(mine, mine: true, onEdit: mine.status == 'REMOVED' ? null : _edit, onDelete: _delete)
            else if (p.canReview)
              ZCard([
                const T('How was it?', 14, Z.navy, w: bold),
                const T('Tap the stars to rate this shop.', 12, Z.secondary),
                Stars(0, size: 26, onRate: _edit),
              ], gap: 4),
            if (p.items.isEmpty && mine == null) T(tr('No reviews yet.'), 13, Z.secondary),
            for (final r in p.items) _ReviewCard(r),
            if (p.nextCursor != null)
              SecondaryButton(tr(vm.loadingMore ? 'Loading…' : 'More reviews'), vm.loadMore, enabled: !vm.loadingMore),
          ], gap: 12, fill: true);
        },
      );
}

class _Summary extends StatelessWidget {
  const _Summary(this.p);
  final ReviewPage p;
  @override
  Widget build(BuildContext context) {
    final most = p.byStar.values.fold<int>(1, (a, b) => b > a ? b : a);
    return ZCard([
      Rw([
        Col([
          T(p.average?.toStringAsFixed(1) ?? '–', 32, Z.navy, w: extraBold, ls: -1),
          Stars(p.average ?? 0, size: 13),
        ], gap: 2, cross: CrossAxisAlignment.center),
        Expanded(
          child: Col([
            for (var k = 5; k >= 1; k--)
              Rw([
                SizedBox(width: 12, child: T('$k', 11, Z.secondary)),
                Expanded(
                  child: Stack(children: [
                    const Bx(h: 6, r: 3, bg: Z.line),
                    FractionallySizedBox(widthFactor: (p.byStar[k] ?? 0) / most, child: const Bx(h: 6, r: 3, bg: Color(0xFFF5A623))),
                  ]),
                ),
              ], gap: 8, fill: true),
          ], gap: 4, fill: true),
        ),
      ], gap: 20, fill: true),
    ], pad: 14);
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard(this.r, {this.mine = false, this.onEdit, this.onDelete});
  final Review r;
  final bool mine;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final u = r.user;
    return ZCard([
      Rw([
        if (u != null) Avatar(u, 32, onTap: mine ? null : () => Nav.go(ProfileRoute(u.id))),
        Expanded(
          child: Col([
            T(mine ? tr('Your review') : (u?.displayName ?? ''), 13, Z.navy, w: bold, maxLines: 1),
            Rw([Stars(r.rating.toDouble(), size: 12), T(Time.ago(r.updatedAt), 10, Z.secondary)], gap: 6),
          ], gap: 2),
        ),
        if (onEdit != null) Pill(tr('Edit'), onEdit!, filled: false, color: Z.purple),
        if (onDelete != null)
          Semantics(button: true, label: tr('Delete'), child: Bx(w: 40, h: 40, align: Alignment.center, onTap: onDelete, child: const Svg('s14/x_circle'))),
      ], gap: 10, fill: true),
      if (r.text.trim().isNotEmpty) T(r.text, 13, Z.navy, lh: 1.45),
      if (mine && r.status == 'PENDING') Tag(tr('Waiting for a moderator · only you can see it'), bg: peach, fg: orange),
      if (mine && r.status == 'REMOVED')
        Tag('${tr('Removed by a moderator')}${r.removedReason != null ? ': ${r.removedReason}' : ''}', bg: blush, fg: Z.coralDeep),
    ], pad: 14, border: mine ? Z.purple : Z.line);
  }
}

class _ReviewEditor extends StatelessWidget {
  const _ReviewEditor(this.vm);
  final ShopReviewsViewModel vm;

  Future<void> _save(BuildContext context) async {
    final outcome = await vm.save();
    if (!context.mounted) return;
    switch (outcome) {
      case ReviewSaveOutcome.visible:
        closeSheet(context);
        toast(tr('Thanks for your review!'));
      case ReviewSaveOutcome.waitingForReview:
        closeSheet(context);
        toast(tr('Saved. A moderator checks it before others can see it.'));
      case ReviewSaveOutcome.failed:
        if (vm.error != null) toast(errorText(vm.error!));
    }
  }

  @override
  Widget build(BuildContext context) => Col([
        T(vm.mine == null ? 'Rate this shop' : 'Edit your review', 18, Z.navy, w: bold),
        Center(child: Stars(vm.draftRating.toDouble(), size: 30, onRate: vm.setDraftRating)),
        Field(vm.draftText, vm.setDraftText, 'What did you like? (optional)', singleLine: false, minHeight: 100, maxLength: 500),
        PrimaryButton(tr('Post review'), () => _save(context), enabled: vm.canSave, loading: vm.busy),
      ], gap: 14, fill: true);
}
