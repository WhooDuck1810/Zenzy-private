import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../../../ui/time.dart';
import '../../map/view/map_helpers.dart' show openDirections, showOnMap;
import '../../map/view/widgets/place_visuals.dart';
import '../../report/view/report_sheet.dart';
import '../viewmodel/shop_detail_view_model.dart';
import '../viewmodel/shop_reviews_view_model.dart';
import 'widgets/deal_banner.dart';
import 'widgets/shop_reviews.dart';

/// UC-12 hồ sơ và menu cửa hàng, UC-13 flash deal. Chỉ vẽ giao diện; trạng thái nằm ở
/// [ShopDetailViewModel].
class ShopDetailPage extends StatefulWidget {
  const ShopDetailPage({super.key, required this.id});
  final String id;
  @override
  State<ShopDetailPage> createState() => _ShopDetailPageState();
}

class _ShopDetailPageState extends State<ShopDetailPage> {
  String get id => widget.id;
  late final vm = ShopDetailViewModel(app.shops, app, widget.id);
  late final reviews = ShopReviewsViewModel(app.shops, widget.id);

  @override
  void dispose() {
    vm.dispose();
    reviews.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: switch (vm.state) {
            Loading() => const Col([TopBar('Shop', onBack: Nav.back), SkeletonList(rows: 3)], fill: true),
            Failed(:final error) => Col([const TopBar('Shop', onBack: Nav.back), ErrorState(errorText(error), vm.reload)], fill: true),
            Ready(value: final shop) => SingleChildScrollView(
                child: Col([
                  SizedBox(
                    height: 180,
                    width: double.infinity,
                    child: Stack(children: [
                      Positioned.fill(
                        child: PlaceHero(icon: 'shop/store', photo: shop.coverUrl, gradient: shopGradient),
                      ),
                      Col([
                        const StatusBarSpace(darkIcons: false),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Rw([
                            const IconBtn('s08/arrow_left', 'Back', Nav.back, bg: Z.white),
                            shop.isOwner
                                ? IconBtn('s11/pencil', 'Edit shop', () => Nav.go(ShopEditorRoute(id)), bg: Z.white)
                                : IconBtn('s10/ellipsis', 'Report', () => showReport('SHOP', id), bg: Z.white),
                          ], fill: true, main: MainAxisAlignment.spaceBetween),
                        ),
                      ], fill: true),
                      if (shop.status != 'APPROVED')
                        Positioned(
                          left: 16,
                          bottom: 16,
                          child: Tag(tr(shop.status == 'PENDING' ? 'Waiting for approval · only you can see it' : 'Rejected'), bg: Z.white, fg: Z.coral),
                        ),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Col([
                      Col([
                        T(shop.name, 24, Z.navy, w: bold, ls: -0.6),
                        if (shop.ratingAverage != null && shop.ratingCount > 0)
                          Rw([
                            Stars(shop.ratingAverage!, size: 14),
                            T('${shop.ratingAverage!.toStringAsFixed(1)} · ${shop.ratingCount} ${tr(shop.ratingCount == 1 ? 'review' : 'reviews')}', 12, Z.secondary,
                                w: semiBold),
                          ], gap: 6),
                        Bx(
                          onTap: () => showOnMap(LatLon(shop.latitude, shop.longitude)),
                          child: Rw([
                            const Svg('s08/map_pin'),
                            Flexible(child: T(shop.address, 12, Z.secondary, maxLines: 2)),
                            T('· ${Time.distance(vm.distanceTo(shop))}', 12, Z.purple, w: semiBold),
                          ], gap: 5),
                        ),
                        if (shop.hours.trim().isNotEmpty)
                          Rw([const Svg('cshop/clock', w: 14, h: 14), T('${tr('Open')} ${shop.hours}', 12, Z.secondary)], gap: 5),
                      ], gap: 7),
                      if (ShopDetailViewModel.showRejection(shop))
                        ZCard([
                          const T('Rejected by an admin', 13, Z.coral, w: bold),
                          T(shop.rejectReason!, 13, Z.navy),
                          const T('Edit the shop to send it for review again.', 11, Z.secondary),
                        ], border: blush),
                      if (shop.activeDeal != null) DealBanner(shop.activeDeal!),
                      if (shop.description.trim().isNotEmpty) T(shop.description, 13, Z.secondary, lh: 1.5),
                      Rw([
                        Expanded(child: PrimaryButton(tr('Directions'), () => openDirections(LatLon(shop.latitude, shop.longitude)), icon: 's06/navigation')),
                        // Cửa hàng chưa duyệt thì bạn bè chưa xem được, nên chưa rủ.
                        if (shop.status == 'APPROVED')
                          Expanded(
                            child: SecondaryButton(
                                tr('Invite friends'),
                                () => Nav.go(NewChatRoute(
                                    draft: tr('Want to go to {place} together?').replaceFirst('{place}', [shop.name, if (shop.address.isNotEmpty) '(${shop.address})'].join(' ')))),
                                icon: 's03/users'),
                          ),
                      ], gap: 8, fill: true),
                      Rw([
                        Expanded(child: SecondaryButton(tr('View on map'), () => showOnMap(LatLon(shop.latitude, shop.longitude)), icon: 's08/map_pin')),
                        if (ShopDetailViewModel.canCreateDeal(shop))
                          Expanded(child: SecondaryButton(tr('Flash deal'), () => Nav.go(DealEditorRoute(id)), icon: 's08/zap')),
                      ], gap: 8, fill: true),
                      const Rw([Expanded(child: T('Menu', 18, Z.navy, w: bold)), T('Prices in VND', 10, Z.secondary)], fill: true),
                      if (shop.menu.isEmpty) T(tr('No menu items yet.'), 13, Z.secondary),
                      if (shop.menu.isNotEmpty)
                        ZCard([
                          for (final (i, m) in shop.menu.indexed) ...[
                            if (i > 0) const ZDivider(),
                            SizedBox(
                              height: 64,
                              child: Rw([
                                m.photoUrl != null
                                    ? NetImage(m.photoUrl, w: 56, h: 56, r: 14)
                                    : const Bx(w: 56, h: 56, r: 14, bg: Z.lavender, align: Alignment.center, child: Svg('s03/coffee', tint: Z.purple)),
                                Expanded(child: T(m.name, 14, Z.navy, w: semiBold)),
                                T(vnd(m.price), 13, Z.navy, w: bold),
                              ], gap: 12, fill: true),
                            ),
                          ],
                        ], pad: 12),
                      if (shop.status == 'APPROVED') ShopReviewsSection(reviews),
                      const NavBarSpace(),
                    ], gap: 14, fill: true),
                  ),
                ], fill: true),
              ),
          },
        ),
      );
}
