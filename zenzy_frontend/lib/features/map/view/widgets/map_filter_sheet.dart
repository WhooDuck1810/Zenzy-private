import 'package:flutter/material.dart' show Material, MaterialType, Slider, SliderTheme, SliderThemeData;
import 'package:flutter/widgets.dart';

import '../../../../data/session.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/i18n.dart';
import '../../../../ui/nav.dart';
import '../../../../ui/topic_icons.dart';
import '../../data/map_filters.dart';
import '../../viewmodel/map_view_model.dart';

const _typeLabels = {'SPORTS': 'Sports', 'STUDY': 'Study', 'EVENT': 'Event', 'OTHER': 'Other'};

/// Sheet bộ lọc của bản đồ: Ghost Mode ở trên cùng (2 chạm từ bản đồ), rồi những gì hiện trên bản đồ,
/// loại sự kiện, cửa hàng có deal, theo sở thích và khoảng cách. Đổi gì áp dụng ngay.
Future<void> showMapFilters(MapViewModel vm) => showSheet<void>((context, _) => ListenableBuilder(
      listenable: Listenable.merge([vm, app.me]),
      builder: (context, _) => _MapFilterSheet(vm),
    ));

class _MapFilterSheet extends StatelessWidget {
  const _MapFilterSheet(this.vm);
  final MapViewModel vm;

  Future<void> _ghost(bool on) async {
    if (!await vm.setGhostMode(on)) toast(tr('Could not save. Check your connection and try again.'));
  }

  @override
  Widget build(BuildContext context) {
    final f = vm.filters;
    final ghost = vm.privacy.ghostMode;
    final interests = app.me.value?.interests ?? const <String>[];
    return Col([
      Rw([
        const Expanded(child: T('Map filters', 20, Z.navy, w: extraBold, ls: -0.4)),
        if (!f.isDefault)
          Bx(minH: 40, pad: const EdgeInsets.symmetric(horizontal: 8), align: Alignment.center, onTap: vm.resetFilters, child: const T('Reset', 13, Z.coral, w: bold)),
      ], fill: true),
      // Ghost Mode trước tiên: ẩn mình nhanh là việc quan trọng nhất của nút này (US-07).
      Bx(
        w: double.infinity,
        r: 16,
        bg: ghost ? Z.purple : Z.lavender,
        pad: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        child: Rw([
          Svg('s05/ghost', w: 22, h: 22, tint: ghost ? Z.white : Z.purple),
          Expanded(
            child: Col([
              T('Ghost Mode', 14, ghost ? Z.white : Z.navy, w: bold),
              T(ghost ? 'Nobody sees your location' : 'Hide your location from everyone', 12, ghost ? Z.white : Z.secondary),
            ], gap: 2),
          ),
          Toggle(ghost, 'Ghost Mode', _ghost, enabled: !vm.savingGhost),
        ], gap: 12, fill: true),
      ),
      Bx(
        minH: 40,
        onTap: () {
          closeSheet(context);
          Nav.go(const PrivacyRoute());
        },
        child: const Rw([Svg('s07/shield_check', w: 16, h: 16), Expanded(child: T('Who sees me, and for how long', 13, Z.purple, w: semiBold)), T('›', 18, Z.purple, w: bold)], gap: 8, fill: true),
      ),
      const T('Show on map', 13, Z.secondary, w: bold),
      Wrap(spacing: 8, runSpacing: 8, children: [
        SelectChip('Friends', f.friends, vm.toggleFriends, icon: 's03/users'),
        SelectChip('Events', f.events, vm.toggleEvents, icon: 's03/calendar_check'),
        SelectChip('Shops', f.shops, vm.toggleShops, icon: 's03/store'),
      ]),
      if (f.events) ...[
        const T('Event types', 13, Z.secondary, w: bold),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in mapEventTypes) SelectChip(_typeLabels[t]!, f.eventTypes.contains(t), () => vm.toggleEventType(t), icon: eventTypeIcon(t)),
        ]),
      ],
      if (f.shops) Wrap(children: [SelectChip('Shops with a deal only', f.dealsOnly, vm.toggleDealsOnly, icon: 's08/zap')]),
      ZCard([
        Rw([
          Expanded(
            child: Col([
              const T('Match my interests', 14, Z.navy, w: bold),
              T(
                interests.isEmpty
                    ? tr('Choose your interests first.')
                    : '${tr('Only events and shops that match your interests. Events of friends always show.')}'
                        '${vm.hiddenByInterests > 0 ? ' · ${vm.hiddenByInterests} ${tr('hidden')}' : ''}',
                12,
                Z.secondary,
                lh: 1.35,
              ),
            ], gap: 3),
          ),
          if (interests.isEmpty)
            Pill(tr('Choose'), () {
              closeSheet(context);
              Nav.go(const InterestsRoute());
            })
          else
            Toggle(f.personalized, 'Match my interests', (_) => vm.togglePersonalized()),
        ], gap: 10, fill: true),
        if (interests.isNotEmpty)
          Bx(
            onTap: () {
              closeSheet(context);
              Nav.go(const InterestsRoute());
            },
            child: T('${tr('My interests')}: ${interests.length} · ${tr('Edit')}', 12, Z.purple, w: semiBold),
          ),
      ], pad: 14, gap: 6),
      Rw([
        const Expanded(child: T('Distance', 13, Z.navy, w: semiBold)),
        T('≤ ${f.radiusKm} km', 13, Z.secondary, w: semiBold),
      ], fill: true),
      Semantics(
        label: tr('Distance'),
        value: '${f.radiusKm} km',
        child: Material(
          type: MaterialType.transparency,
          child: SliderTheme(
            data: const SliderThemeData(
              activeTrackColor: Z.coral,
              inactiveTrackColor: Z.line,
              thumbColor: Z.coral,
              overlayColor: Color(0x22FF5C5C),
              trackHeight: 4,
            ),
            child: Slider(
              min: MapFilters.minRadiusKm.toDouble(),
              max: MapFilters.maxRadiusKm.toDouble(),
              divisions: MapFilters.maxRadiusKm - MapFilters.minRadiusKm,
              value: f.radiusKm.toDouble(),
              onChanged: (v) => vm.setRadiusKm(v.round()),
            ),
          ),
        ),
      ),
    ], gap: 12, fill: true);
  }
}
