import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/api.dart' show online;
import '../../data/models.dart';
import '../../data/session.dart';
import '../components.dart';
import '../design/design.dart';
import '../i18n.dart';
import '../nav.dart';
import '../shell.dart';
import '../state.dart';
import '../time.dart';
import '../../features/events/view/place_picker.dart' show pickPlace;
import '../../features/map/view/map_helpers.dart' show showOnMap;

/// Đếm ngược flash deal (US-13: thời gian còn lại; huy hiệu biến mất khi deal kết thúc).
class DealBanner extends StatefulWidget {
  const DealBanner(this.d, {super.key});
  final Deal d;
  @override
  State<DealBanner> createState() => _DealBannerState();
}

class _DealBannerState extends State<DealBanner> {
  late int left = widget.d.remainingSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (left <= 0) return _timer?.cancel();
      setState(() => left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    if (left <= 0 && d.status == 'ACTIVE') return const SizedBox.shrink();
    return Bx(
      w: double.infinity,
      r: 16,
      bg: Z.white,
      border: blush,
      shadow: zShadow(alpha(Z.coral, 0.12), 12, 6),
      pad: const EdgeInsets.all(13),
      child: Rw([
        const Bx(w: 40, h: 40, r: 12, bg: blush, align: Alignment.center, child: Svg('s08/zap', tint: Z.coral)),
        Expanded(
          child: Col([
            Rw([const T('FLASH DEAL', 10, Z.coral, w: extraBold, ls: 0.8), Tag(d.discount, bg: Z.coral, fg: Z.white)], gap: 8),
            T(d.title, 14, Z.navy, w: semiBold),
            T(d.status == 'ACTIVE' ? Time.remaining(left) : tr(d.status[0] + d.status.substring(1).toLowerCase()), 11, Z.secondary),
          ], gap: 4),
        ),
      ], gap: 10, fill: true),
    );
  }
}

/// UC-12 hồ sơ và menu cửa hàng, UC-13 flash deal.
class ShopDetailPage extends StatelessWidget {
  const ShopDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => Load<Shop>(
        loader: () async => online(await app.shops.detail(id)),
        builder: (context, vm) => Screen(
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
                        child: shop.coverUrl != null
                            ? NetImage(shop.coverUrl)
                            : Bx(bg: Z.navy, align: Alignment.center, child: Svg('shop/store', w: 56, h: 56, tint: alpha(Z.white, 0.5))),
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
                        Rw([
                          const Svg('s08/map_pin'),
                          Flexible(child: T(shop.address, 12, Z.secondary, maxLines: 2)),
                          T('· ${Time.distance(LatLon(shop.latitude, shop.longitude).distanceTo(app.center))}', 12, Z.purple, w: semiBold),
                        ], gap: 5),
                        if (shop.hours.trim().isNotEmpty)
                          Rw([const Svg('cshop/clock', w: 14, h: 14), T('${tr('Open')} ${shop.hours}', 12, Z.secondary)], gap: 5),
                      ], gap: 7),
                      if (shop.rejectReason != null && shop.isOwner)
                        ZCard([
                          const T('Rejected by an admin', 13, Z.coral, w: bold),
                          T(shop.rejectReason!, 13, Z.navy),
                          const T('Edit the shop to send it for review again.', 11, Z.secondary),
                        ], border: blush),
                      if (shop.activeDeal != null) DealBanner(shop.activeDeal!),
                      if (shop.description.trim().isNotEmpty) T(shop.description, 13, Z.secondary, lh: 1.5),
                      Rw([
                        Expanded(
                          child: SecondaryButton(tr('View on map'), () => showOnMap(LatLon(shop.latitude, shop.longitude)), icon: 's06/navigation'),
                        ),
                        if (shop.isOwner && shop.status == 'APPROVED')
                          Expanded(child: PrimaryButton(tr('Flash deal'), () => Nav.go(DealEditorRoute(id)), icon: 's08/zap')),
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
                      const NavBarSpace(),
                    ], gap: 14, fill: true),
                  ),
                ], fill: true),
              ),
          },
        ),
      );
}

class _MenuDraft {
  _MenuDraft(this.name, this.price, this.photo);
  String name;
  String price;
  String? photo;
}

/// UC-14: tạo cửa hàng (ở trạng thái PENDING tới khi admin duyệt) hoặc sửa.
class ShopEditorPage extends StatefulWidget {
  const ShopEditorPage({super.key, this.id});
  final String? id;
  @override
  State<ShopEditorPage> createState() => _ShopEditorPageState();
}

class _ShopEditorPageState extends State<ShopEditorPage> {
  String name = '', desc = '', address = '', hours = '';
  String? cover;
  LatLon at = app.center;
  final menu = <_MenuDraft>[];
  String? error;
  bool busy = false, coverBusy = false;
  int photoFor = -1;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    final id = widget.id;
    if (id != null) {
      app.shops.detail(id).then((s) {
        if (!mounted) return;
        setState(() {
          name = s.name;
          desc = s.description;
          address = s.address;
          hours = s.hours;
          cover = s.coverUrl;
          at = LatLon(s.latitude, s.longitude);
          menu
            ..clear()
            ..addAll([for (final m in s.menu) _MenuDraft(m.name, m.price.round().toString(), m.photoUrl)]);
          _version++;
        });
      }, onError: (_) {});
    }
  }

  Future<void> _submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    final fields = {
      'name': name.trim(),
      'description': desc.trim(),
      'address': address.trim(),
      'hours': hours.trim(),
      'latitude': at.latitude,
      'longitude': at.longitude,
      'cover_url': cover,
      'menu': [for (final m in menu) {'name': m.name.trim(), 'price': double.tryParse(m.price) ?? 0, 'photo_url': m.photo}],
    };
    try {
      final id = widget.id;
      final s = id == null ? await app.shops.create(fields) : await app.shops.update(id, fields);
      toast(tr(s.status == 'PENDING' ? "Sent for review. We'll notify you when it's approved." : 'Saved'));
      id == null ? Nav.replace(const MyShopsRoute()) : Nav.back();
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = name.trim().length >= 2 && address.trim().length >= 3 && menu.every((m) => m.name.trim().isNotEmpty && double.tryParse(m.price) != null);
    return Screen(
      bg: Z.white,
      child: ImePadding(
        child: Col([
          TopBar(widget.id == null ? 'Create shop' : 'Edit shop', onBack: Nav.back),
          PageBody(key: ValueKey(_version), [
            if (widget.id == null) const ZCard([T('Your shop will be visible on Zenzy after an admin approves it.', 12, Z.secondary, lh: 1.4)], border: Z.lavender),
            Bx(
              w: double.infinity,
              h: 150,
              r: 16,
              bg: Z.lavender,
              clip: true,
              onTap: () async {
                setState(() => coverBusy = true);
                final url = await pickAndUpload('SHOP_IMAGE');
                if (mounted) {
                  setState(() {
                  coverBusy = false;
                  if (url != null) cover = url;
                });
                }
              },
              child: Stack(alignment: Alignment.center, children: [
                if (cover != null) Positioned.fill(child: NetImage(cover)),
                Bx(
                  r: 100,
                  bg: Z.white,
                  pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Rw([const Svg('cshop/camera'), T(coverBusy ? 'Uploading…' : (cover == null ? 'Add cover photo' : 'Change cover'), 12, Z.navy, w: semiBold)], gap: 6),
                ),
              ]),
            ),
            Field(name, (v) => setState(() => name = v), 'Shop name', label: tr('Shop name'), maxLength: 80),
            Field(desc, (v) => desc = v, 'What makes your place special?', label: tr('Description'), singleLine: false, minHeight: 90, maxLength: 1000),
            Field(address, (v) => setState(() => address = v), 'Street, ward, district', label: tr('Address'), maxLength: 200),
            Bx(
              w: double.infinity,
              minH: 52,
              r: 16,
              bg: Z.white,
              border: Z.lavender,
              pad: const EdgeInsets.symmetric(horizontal: 16),
              onTap: () async {
                final p = await pickPlace(at);
                if (p != null) setState(() => at = p);
              },
              child: Rw([const Svg('cshop/map_pin'), Expanded(child: T(tr('Location on the map'), 14, Z.navy)), const T('Change', 12, Z.coral, w: bold)],
                  gap: 10, fill: true),
            ),
            Field(hours, (v) => hours = v, 'e.g. 07:00 – 22:00', label: tr('Opening hours'), icon: 'cshop/clock', maxLength: 60),
            SectionTitle(tr('Menu'), action: tr('Add item'), onAction: () => setState(() => menu.add(_MenuDraft('', '', null)))),
            for (final (i, m) in menu.indexed)
              Rw([
                Bx(
                  w: 52,
                  h: 52,
                  r: 12,
                  bg: Z.lavender,
                  clip: true,
                  align: Alignment.center,
                  onTap: () async {
                    setState(() => photoFor = i);
                    final url = await pickAndUpload('SHOP_IMAGE');
                    if (mounted) {
                      setState(() {
                      if (url != null && i < menu.length) menu[i].photo = url;
                      photoFor = -1;
                    });
                    }
                  },
                  child: m.photo != null ? NetImage(m.photo) : Svg(photoFor == i ? 's04/loader_circle' : 'cshop/camera'),
                ),
                Expanded(flex: 14, child: Field(m.name, (v) => setState(() => m.name = v), 'Item name', maxLength: 80)),
                Expanded(
                  flex: 10,
                  child: Field(m.price, (v) => setState(() => m.price = v), 'Price', keyboard: TextInputType.number, digitsOnly: true, maxLength: 10),
                ),
                Bx(
                  w: 40,
                  h: 40,
                  align: Alignment.center,
                  onTap: () => setState(() {
                    menu.removeAt(i);
                    _version++;
                  }),
                  child: const Svg('cshop/trash_2'),
                ),
              ], gap: 8, fill: true),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Col([
              if (error != null) T(error!, 13, Z.coral, w: semiBold),
              PrimaryButton(widget.id == null ? tr('Submit for review') : tr('Save changes'), _submit, enabled: ok, loading: busy),
              const NavBarSpace(),
            ], gap: 8, fill: true),
          ),
        ], fill: true, max: true),
      ),
    );
  }
}

/// Cửa hàng của người dùng với trạng thái duyệt, deal và lý do bị từ chối (UC-14, UC-15).
class MyShopsPage extends StatelessWidget {
  const MyShopsPage({super.key});

  @override
  Widget build(BuildContext context) => Load<List<Shop>>(
        loader: () async => online(await app.shops.mine()),
        builder: (context, vm) => Screen(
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
                      for (final shop in value) ...[_ShopCard(shop), gap(12)],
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
  const _ShopCard(this.shop);
  final Shop shop;
  @override
  Widget build(BuildContext context) => Load<List<Deal>>(
        loader: () async => online(shop.status == 'APPROVED' ? await app.shops.deals(shop.id) : <Deal>[]),
        builder: (context, dealsVm) {
          final deals = dealsVm.value ?? const <Deal>[];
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
                Expanded(child: Col([T(shop.name, 15, Z.navy, w: bold), T('${shop.menu.length} ${tr('menu items')}', 11, Z.secondary)], gap: 3)),
                switch (shop.status) {
                  'APPROVED' => Tag(tr('Approved'), bg: mint, fg: green),
                  'PENDING' => Tag(tr('Pending review'), bg: peach, fg: orange),
                  _ => Tag(tr('Rejected'), bg: blush, fg: Z.coral),
                },
              ], gap: 12, fill: true),
            ),
            if (shop.status == 'REJECTED' && shop.rejectReason != null) T('${tr('Reason')}: ${shop.rejectReason}', 12, Z.coral),
            for (final d in deals) ...[
              DealBanner(d),
              Align(
                alignment: Alignment.centerRight,
                child: Pill(tr('End deal early'), () async {
                  try {
                    await app.shops.endDeal(shop.id, d.id);
                    dealsVm.reload();
                  } catch (e) {
                    toast(errorText(e));
                  }
                }, filled: false),
              ),
            ],
            Rw([
              Expanded(child: SecondaryButton(tr('Edit shop'), () => Nav.go(ShopEditorRoute(shop.id)))),
              if (shop.status == 'APPROVED') Expanded(child: PrimaryButton(tr('New deal'), () => Nav.go(DealEditorRoute(shop.id)), icon: 's08/zap')),
            ], gap: 8, fill: true),
          ]);
        },
      );
}

/// UC-15: tạo flash deal (tiêu đề, mức giảm, bắt đầu và kết thúc).
class DealEditorPage extends StatefulWidget {
  const DealEditorPage({super.key, required this.shopId});
  final String shopId;
  @override
  State<DealEditorPage> createState() => _DealEditorPageState();
}

class _DealEditorPageState extends State<DealEditorPage> {
  static const options = [1, 2, 4, 8, 24];
  String title = '', discount = '';
  int hours = 1;
  String? error;
  bool busy = false;

  @override
  Widget build(BuildContext context) => Screen(
        bg: Z.white,
        child: ImePadding(
          child: Col([
            const TopBar('New flash deal', onBack: Nav.back),
            PageBody([
              Field(title, (v) => setState(() => title = v), 'e.g. Happy hour matcha', label: tr('Deal title'), maxLength: 80),
              Field(discount, (v) => setState(() => discount = v), 'e.g. -20% or Buy 1 get 1', label: tr('Discount'), maxLength: 40),
              const T('Runs for', 13, Z.navy, w: bold),
              Segmented([for (final h in options) '$h h'], options.indexOf(hours), (i) => setState(() => hours = options[i])),
              T('${tr('Starts now and ends at')} ${Time.formatLocal(DateTime.now().add(Duration(hours: hours)))}', 12, Z.secondary),
              if (error != null) T(error!, 13, Z.coral, w: semiBold),
              PrimaryButton(tr('Publish deal'), () async {
                setState(() => busy = true);
                try {
                  await app.shops.createDeal(widget.shopId, title.trim(), discount.trim(), null, Time.inHours(hours.toDouble()));
                  toast(tr('Your deal is live on the map'));
                  Nav.back();
                } catch (e) {
                  if (mounted) setState(() => error = errorText(e));
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              }, enabled: title.trim().length >= 2 && discount.trim().isNotEmpty, loading: busy, icon: 's08/zap'),
            ]),
          ], fill: true, max: true),
        ),
      );
}

// ---------------------------------------------------------------------------------------------
// UC-16: báo cáo nội dung hoặc người dùng
// ---------------------------------------------------------------------------------------------

const _reasons = [
  ('SPAM', 'Spam'),
  ('SCAM', 'Scam'),
  ('HARASSMENT', 'Harassment'),
  ('ILLEGAL', 'Illegal content'),
  ('SENSITIVE', 'Sensitive content'),
  ('OTHER', 'Other'),
];

/// Mở form báo cáo. [onReported] chạy sau khi gửi thành công.
void showReport(String targetType, String targetId, {VoidCallback? onReported}) {
  String? reason;
  var note = '';
  var busy = false;
  showSheet<void>((context, setSheet) => Col([
        T(tr('Report'), 20, Z.navy, w: extraBold),
        const T('Why are you reporting this? Our moderators review every report.', 13, Z.secondary, lh: 1.4),
        for (final (code, label) in _reasons)
          Bx(
            w: double.infinity,
            minH: 48,
            r: 12,
            bg: reason == code ? const Color(0xFFF5F2FD) : Z.white,
            border: reason == code ? Z.purple : Z.line,
            pad: const EdgeInsets.symmetric(horizontal: 14),
            onTap: () => setSheet(() => reason = code),
            child: Rw([Expanded(child: T(label, 14, Z.navy, w: semiBold)), if (reason == code) const Svg('s07/check')], fill: true),
          ),
        Field(note, (v) => note = v, 'Add a note (optional)', maxLength: 500),
        PrimaryButton(tr('Send report'), () async {
          setSheet(() => busy = true);
          try {
            final r = await app.reports.report(targetType, targetId, reason!, note.trim());
            toast(tr(r.created ? 'Thanks. The report was sent to our moderators.' : 'You already reported this.'));
            onReported?.call();
            if (context.mounted) closeSheet(context);
          } catch (e) {
            toast(errorText(e));
          } finally {
            if (context.mounted) setSheet(() => busy = false);
          }
        }, enabled: reason != null, loading: busy),
      ], gap: 14, fill: true));
}
