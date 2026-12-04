import 'package:flutter/material.dart' show Material, MaterialType, Slider, SliderTheme, SliderThemeData;
import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/time.dart';
import '../viewmodel/search_view_model.dart';
import 'map_helpers.dart';

/// Tìm kiếm (UC-04). Chỉ vẽ giao diện; ô tìm, bộ lọc và kết quả nằm ở [SearchViewModel].
/// Dưới các tab là bộ lọc: loại sự kiện, cửa hàng có ưu đãi và thanh trượt khoảng cách.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.query = ''});
  final String query;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final vm = SearchViewModel(app.map, app.users, app, query: widget.query);

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          bg: Z.white,
          child: Col([
            const StatusBarSpace(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Rw([
                const Bx(w: 48, h: 48, align: Alignment.center, onTap: Nav.back, child: Svg('s07/arrow_left')),
                Expanded(child: Field(vm.query, vm.setQuery, 'Search places, events, friends...', icon: 's03/search', maxLength: 80)),
              ], fill: true),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Segmented(
                  [tr('All'), tr('Shops'), tr('Events'), tr('People')], vm.filter.index, (i) => vm.setFilter(SearchFilter.values[i])),
            ),
            if (vm.showsDistance) _Filters(vm),
            Expanded(
              child: ImePadding(
                child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                  gap(6),
                  if (vm.error != null) T(errorText(vm.error!), 13, Z.coral),
                  for (final u in vm.people)
                    Bx(
                      minH: 60,
                      onTap: () => Nav.go(ProfileRoute(u.user.id)),
                      child: Rw([
                        Avatar(u.user, 40),
                        Expanded(child: Col([T(u.user.displayName, 14, Z.navy, w: bold), T('@${u.user.username}', 11, Z.secondary)])),
                        Tag(tr('Person')),
                      ], gap: 12, fill: true),
                    ),
                  for (final h in vm.results ?? const []) ...[
                    Bx(
                      w: double.infinity,
                      minH: 64,
                      r: 16,
                      bg: Z.white,
                      border: Z.line,
                      pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      onTap: () => showOnMap(LatLon(h.latitude, h.longitude)),
                      child: Rw([
                        Bx(
                          w: 40,
                          h: 40,
                          circle: true,
                          bg: h.type == 'SHOP' ? Z.navy : Z.coral,
                          align: Alignment.center,
                          child: Svg(h.type == 'SHOP' ? 'shop/store' : 's03/calendar_check', w: 18, h: 18, tint: Z.white),
                        ),
                        Expanded(
                          child: Col([
                            T(h.name ?? h.title ?? '', 14, Z.navy, w: bold, maxLines: 1),
                            T([if (h.distanceM != null) Time.distance(h.distanceM), ?(h.address ?? h.placeName)].join(' · '), 11, Z.secondary,
                                maxLines: 1),
                          ], gap: 2),
                        ),
                        Bx(
                          w: 44,
                          h: 44,
                          align: Alignment.center,
                          onTap: () => Nav.go(h.type == 'SHOP' ? ShopDetailRoute(h.id) : EventDetailRoute(h.id)),
                          child: const Svg('conv/arrow_up_right'),
                        ),
                      ], gap: 12, fill: true),
                    ),
                    gap(8),
                  ],
                  if (vm.noResults)
                    EmptyState('No results',
                        tr(vm.filtersActive ? 'Try fewer filters or a longer distance.' : 'Try another name or place.'),
                        icon: 's03/search'),
                ]),
              ),
            ),
          ], fill: true, max: true),
        ),
      );
}

/// Bộ lọc của màn Tìm kiếm: chip loại sự kiện và "Có ưu đãi", rồi thanh trượt khoảng cách.
class _Filters extends StatelessWidget {
  const _Filters(this.vm);
  final SearchViewModel vm;

  static const _typeLabels = {'SPORTS': 'Sports', 'STUDY': 'Study', 'EVENT': 'Event', 'OTHER': 'Other'};

  @override
  Widget build(BuildContext context) {
    // Nấc cuối của thanh trượt là "mọi khoảng cách".
    const any = SearchViewModel.maxRadiusKm + 1;
    final km = vm.radiusKm;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Col([
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Rw([
            if (vm.showsEventTypes)
              for (final t in searchEventTypes) _FilterChip(_typeLabels[t]!, vm.eventTypes.contains(t), () => vm.toggleEventType(t)),
            if (vm.showsDeals) _FilterChip('With a deal', vm.dealsOnly, vm.toggleDeals, icon: 'shop/store'),
          ], gap: 8),
        ),
        Rw([
          const T('Distance', 13, Z.navy, w: semiBold),
          Expanded(child: T(km == null ? tr('Any distance') : '≤ $km km', 13, Z.secondary)),
          if (vm.filtersActive)
            Bx(
              minH: 36,
              pad: const EdgeInsets.symmetric(horizontal: 8),
              align: Alignment.center,
              onTap: vm.clearFilters,
              child: const T('Clear filters', 12, Z.coral, w: semiBold),
            ),
        ], gap: 8, fill: true),
        Semantics(
          label: tr('Distance'),
          value: km == null ? tr('Any distance') : '$km km',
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
                min: 1,
                max: any.toDouble(),
                divisions: any - 1,
                value: (km ?? any).toDouble(),
                onChanged: (v) => vm.setRadiusKm(v.round() >= any ? null : v.round()),
              ),
            ),
          ),
        ),
      ], gap: 4),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(this.label, this.selected, this.onTap, {this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? icon;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Bx(
          minH: 36,
          circle: true,
          bg: selected ? Z.coral : Z.white,
          border: selected ? null : Z.border,
          pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          onTap: onTap,
          child: Rw([
            if (icon != null) Svg(icon!, w: 14, h: 14, tint: selected ? Z.white : Z.navy),
            T(label, 12, selected ? Z.white : Z.navy, w: semiBold),
          ], gap: 6),
        ),
      );
}
