import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/time.dart';
import '../viewmodel/flash_deal_view_model.dart';

/// UC-15: tạo flash deal. Chỉ vẽ form; dữ liệu nhập và việc gửi nằm ở [FlashDealViewModel].
class DealEditorPage extends StatefulWidget {
  const DealEditorPage({super.key, required this.shopId});
  final String shopId;
  @override
  State<DealEditorPage> createState() => _DealEditorPageState();
}

class _DealEditorPageState extends State<DealEditorPage> {
  late final vm = FlashDealViewModel(app.shops, widget.shopId);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (!await vm.submit()) return;
    toast(tr('Your deal is live on the map'));
    Nav.back();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          bg: Z.white,
          child: ImePadding(
            child: Col([
              const TopBar('New flash deal', onBack: Nav.back),
              PageBody([
                Field(vm.title, vm.setTitle, 'e.g. Happy hour matcha', label: tr('Deal title'), maxLength: 80),
                Field(vm.discount, vm.setDiscount, 'e.g. -20% or Buy 1 get 1', label: tr('Discount'), maxLength: 40),
                const T('Runs for', 13, Z.navy, w: bold),
                Segmented([for (final h in dealDurations) '$h h'], dealDurations.indexOf(vm.hours), (i) => vm.setHours(dealDurations[i])),
                T('${tr('Starts now and ends at')} ${Time.formatLocal(vm.endsAt)}', 12, Z.secondary),
                if (vm.error != null) T(errorText(vm.error!), 13, Z.coral, w: semiBold),
                PrimaryButton(tr('Publish deal'), _publish, enabled: vm.canSubmit, loading: vm.busy, icon: 's08/zap'),
              ]),
            ], fill: true, max: true),
          ),
        ),
      );
}
