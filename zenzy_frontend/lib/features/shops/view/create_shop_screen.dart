import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart';
import '../../events/view/place_picker.dart' show pickPlace;
import '../../interests/interests.dart';
import '../viewmodel/create_shop_view_model.dart';

/// UC-14: tạo hoặc sửa cửa hàng. Chỉ vẽ form, mở thư viện ảnh và bản đồ chọn vị trí; dữ liệu nhập,
/// kiểm tra hợp lệ và việc gửi nằm ở [CreateShopViewModel].
class ShopEditorPage extends StatefulWidget {
  const ShopEditorPage({super.key, this.id});
  final String? id;
  @override
  State<ShopEditorPage> createState() => _ShopEditorPageState();
}

class _ShopEditorPageState extends State<ShopEditorPage> {
  late final vm = CreateShopViewModel(app.shops, editingId: widget.id, latitude: app.center.latitude, longitude: app.center.longitude);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = await vm.submit();
    if (s == null) return;
    toast(tr(s.status == 'PENDING' ? "Sent for review. We'll notify you when it's approved." : 'Saved'));
    vm.editing ? Nav.back() : Nav.replace(const MyShopsRoute());
  }

  Future<void> _pickCover() async {
    vm.startCoverUpload();
    final p = await pickAndUploadCover('SHOP_IMAGE');
    vm.finishCoverUpload(p?.url, p?.thumbUrl);
  }

  Future<void> _pickItemPhoto(int i) async {
    vm.startItemPhotoUpload(i);
    vm.finishItemPhotoUpload(i, await pickAndUpload('SHOP_IMAGE'));
  }

  Future<void> _pickLocation() async {
    final p = await pickPlace(LatLon(vm.latitude, vm.longitude));
    if (p != null) vm.setLocation(p.latitude, p.longitude);
  }

  void _pickTopics() => showSheet<void>((context, _) => ListenableBuilder(listenable: vm, builder: (context, _) => _TopicSheet(vm)));

  String get _topicText {
    String names(List<String> ids) => ids.map((id) => tr(interestLabel(id))).join(', ');
    if (vm.topics.isNotEmpty) return names(vm.topics);
    if (vm.guessedTopics.isNotEmpty) return '${tr('Guessed from your text')}: ${names(vm.guessedTopics)}';
    return tr('Helps people who like it find your shop');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          bg: Z.white,
          child: ImePadding(
            child: Col([
              TopBar(vm.editing ? 'Edit shop' : 'Create shop', onBack: Nav.back),
              PageBody(key: ValueKey(vm.formVersion), [
                if (!vm.editing)
                  const ZCard([T('Your shop will be visible on Zenzy after an admin approves it.', 12, Z.secondary, lh: 1.4)], border: Z.lavender),
                Bx(
                  w: double.infinity,
                  h: 150,
                  r: 16,
                  bg: Z.lavender,
                  clip: true,
                  onTap: _pickCover,
                  child: Stack(alignment: Alignment.center, children: [
                    if (vm.coverUrl != null) Positioned.fill(child: NetImage(vm.coverUrl)),
                    Bx(
                      r: 100,
                      bg: Z.white,
                      pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Rw([
                        const Svg('cshop/camera'),
                        T(vm.coverUploading ? 'Uploading…' : (vm.coverUrl == null ? 'Add cover photo' : 'Change cover'), 12, Z.navy, w: semiBold),
                      ], gap: 6),
                    ),
                  ]),
                ),
                Field(vm.name, vm.setName, 'Shop name', label: tr('Shop name'), maxLength: 80),
                Field(vm.description, vm.setDescription, 'What makes your place special?',
                    label: tr('Description'), singleLine: false, minHeight: 90, maxLength: 1000),
                Bx(
                  w: double.infinity,
                  minH: 52,
                  r: 16,
                  bg: Z.white,
                  border: Z.inputBorder,
                  pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  onTap: _pickTopics,
                  child: Rw([
                    Svg(vm.topics.isEmpty ? 't/other' : 't/${vm.topics.first}', w: 18, h: 18, tint: Z.purple),
                    Expanded(child: Col([T(tr('Shop topics'), 14, Z.navy), T(_topicText, 12, Z.secondary, lh: 1.35)], gap: 2)),
                    T(vm.topics.isEmpty ? 'Choose' : 'Change', 12, Z.coral, w: bold),
                  ], gap: 10, fill: true),
                ),
                Field(vm.address, vm.setAddress, 'Street, ward, district', label: tr('Address'), maxLength: 200),
                Bx(
                  w: double.infinity,
                  minH: 52,
                  r: 16,
                  bg: Z.white,
                  border: Z.inputBorder,
                  pad: const EdgeInsets.symmetric(horizontal: 16),
                  onTap: _pickLocation,
                  child: Rw([const Svg('cshop/map_pin'), Expanded(child: T(tr('Location on the map'), 14, Z.navy)), const T('Change', 12, Z.coral, w: bold)],
                      gap: 10, fill: true),
                ),
                Field(vm.hours, vm.setHours, 'e.g. 07:00 – 22:00', label: tr('Opening hours'), icon: 'cshop/clock', maxLength: 60),
                SectionTitle(tr('Menu'), action: tr('Add item'), onAction: vm.addItem),
                for (final (i, m) in vm.menu.indexed)
                  Rw([
                    Bx(
                      w: 52,
                      h: 52,
                      r: 12,
                      bg: Z.lavender,
                      clip: true,
                      align: Alignment.center,
                      onTap: () => _pickItemPhoto(i),
                      child: m.photoUrl != null ? NetImage(m.photoUrl) : Svg(vm.photoUploadingFor == i ? 's04/loader_circle' : 'cshop/camera'),
                    ),
                    Expanded(flex: 14, child: Field(m.name, (v) => vm.setItemName(i, v), 'Item name', maxLength: 80)),
                    Expanded(
                      flex: 10,
                      child: Field(m.price, (v) => vm.setItemPrice(i, v), 'Price', keyboard: TextInputType.number, digitsOnly: true, maxLength: 10),
                    ),
                    Bx(w: 40, h: 40, align: Alignment.center, onTap: () => vm.removeItem(i), child: const Svg('cshop/trash_2')),
                  ], gap: 8, fill: true),
              ]),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Col([
                  if (vm.error != null) T(errorText(vm.error!), 13, Z.coral, w: semiBold),
                  PrimaryButton(vm.editing ? tr('Save changes') : tr('Submit for review'), _submit, enabled: vm.canSubmit, loading: vm.busy),
                  const NavBarSpace(),
                ], gap: 8, fill: true),
              ),
            ], fill: true, max: true),
          ),
        ),
      );
}

/// Chọn chủ đề của quán (cùng danh sách với sở thích của người dùng), đồ ăn uống trước.
class _TopicSheet extends StatelessWidget {
  const _TopicSheet(this.vm);
  final CreateShopViewModel vm;

  void _toggle(String id) {
    if (!vm.toggleTopic(id)) toast(tr('Pick up to 3 topics'));
  }

  @override
  Widget build(BuildContext context) {
    final food = interestGroups.firstWhere((g) => g.label == 'Food & drink');
    return Col([
      const T('What is your shop about?', 20, Z.navy, w: extraBold, ls: -0.4),
      const T('Pick up to 3 topics. People who like them still see your shop when they filter the map.', 13, Z.secondary, lh: 1.45),
      for (final g in [food, ...interestGroups.where((g) => g != food)])
        Col([
          T(g.label, 13, Z.secondary, w: bold),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in g.items.entries) SelectChip(e.value, vm.topics.contains(e.key), () => _toggle(e.key), icon: 't/${e.key}'),
          ]),
        ], gap: 8, fill: true),
      PrimaryButton(tr('Done'), () => closeSheet(context)),
    ], gap: 14, fill: true);
  }
}
