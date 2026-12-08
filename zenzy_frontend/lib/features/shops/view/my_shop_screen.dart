import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/state.dart';
import '../viewmodel/my_shop_view_model.dart';
import 'widgets/deal_banner.dart';

/// Cửa hàng của người dùng (UC-14, UC-15). Chỉ vẽ giao diện; trạng thái nằm ở [MyShopViewModel].
class MyShopsPage extends StatefulWidget {
  const MyShopsPage({super.key});
  @override
  State<MyShopsPage> createState() => _MyShopsPageState();
}

class _MyShopsPageState extends State<MyShopsPage> {
  late final vm = MyShopViewModel(app.shops);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  /// Mở form rồi tải lại khi quay về, để thẻ hiện đúng thứ vừa sửa.
  Future<void> _open(AppRoute form) async {
    await Nav.go(form);
    if (mounted) await vm.reload(silent: true);
  }

  Future<void> _endDeal(Shop shop, Deal d) async {
    if (!await vm.endDeal(shop.id, d.id) && vm.error != null) toast(errorText(vm.error!));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          child: Stack(children: [
            Col([
              const TopBar('My shop', onBack: Nav.back),
              Expanded(
                child: switch (vm.state) {
                  Loading() => const SkeletonList(),
                  Failed(:final error) => ErrorState(errorText(error), vm.reload),
                  Ready(:final value) when value.isEmpty => SingleChildScrollView(
                      child: EmptyState('Your first shop starts here', tr('List your shop, menu and flash deals for people nearby.'),
                          action: tr('Create shop'), icon: 'shop/store', onAction: () => Nav.go(const ShopEditorRoute())),
                    ),
                  Ready(:final value) => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 96), children: [
                      for (final shop in value) ...[
                        _ShopCard(shop, vm.dealsOf(shop.id), (d) => _endDeal(shop, d), _open),
                        gap(12),
                      ],
                    ]),
                },
              ),
            ], fill: true, max: true),
            Fab(() => Nav.go(const ShopEditorRoute()), 'Create shop'),
          ]),
        ),
      );
}

class _ShopCard extends StatelessWidget {
  const _ShopCard(this.shop, this.deals, this.onEndDeal, this.onOpen);
  final Shop shop;
  final List<Deal> deals;
  final ValueChanged<Deal> onEndDeal;
  final ValueChanged<AppRoute> onOpen;

  @override
  Widget build(BuildContext context) {
    return ZCard([
      Bx(
        onTap: () => Nav.go(ShopDetailRoute(shop.id)),
        child: Rw([
          Bx(
            w: 48,
            h: 48,
            r: 14,
            bg: Z.navy,
            clip: true,
            align: Alignment.center,
            child: shop.coverUrl != null ? NetImage(shop.coverUrl) : const Svg('shop/store', tint: Z.white),
          ),
          Expanded(child: Col([T(shop.name, 15, Z.navy, w: bold), T('${shop.menu.length} ${tr('menu items')}', 12, Z.secondary)], gap: 3)),
          switch (shop.status) {
            'APPROVED' => Tag(tr('Approved'), bg: mint, fg: green),
            'PENDING' => Tag(tr('Pending review'), bg: peach, fg: orange),
            _ => Tag(tr('Rejected'), bg: blush, fg: Z.coralDeep),
          },
        ], gap: 12, fill: true),
      ),
      if (shop.status == 'REJECTED' && shop.rejectReason != null) T('${tr('Reason')}: ${shop.rejectReason}', 12, Z.coral),
      if (shop.tags.isEmpty)
        const T('No topic yet, so people who filter the map by interests do not see this shop. Tap Edit shop to choose.', 12, Z.secondary, lh: 1.4),
      for (final d in deals) ...[
        DealBanner(d),
        Align(
          alignment: Alignment.centerRight,
          child: Pill(tr('End deal early'), () => onEndDeal(d), filled: false),
        ),
      ],
      Rw([
        Expanded(child: SecondaryButton(tr('Edit shop'), () => onOpen(ShopEditorRoute(shop.id)))),
        if (shop.status == 'APPROVED') Expanded(child: PrimaryButton(tr('New deal'), () => onOpen(DealEditorRoute(shop.id)), icon: 's08/zap')),
      ], gap: 8, fill: true),
    ]);
  }
}
