import 'package:flutter/material.dart' show Material, MaterialType, Slider, SliderTheme, SliderThemeData;
import 'package:flutter/widgets.dart';

import '../../../data/models.dart';
import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/time.dart';
import '../../../ui/topic_icons.dart';
import '../viewmodel/search_view_model.dart';
import 'map_helpers.dart';
import 'widgets/place_visuals.dart';

/// Tìm kiếm (UC-04). Chỉ vẽ giao diện; ô tìm, bộ lọc và kết quả nằm ở [SearchViewModel].
/// Dưới các tab là một hàng chip lọc: khoảng cách, cửa hàng có ưu đãi và loại sự kiện.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.query = ''});
  final String query;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final vm = SearchViewModel(app.map, app.users, app, query: widget.query);

  @override
  void initState() {
    super.initState();
    vm.loadNearby();
  }

  /// Chưa gõ gì: gợi ý những gì ở gần; mục Mọi người thì nhắc cách tìm.
  List<Widget> _suggestions() {
    if (vm.filter == SearchFilter.people) {
      return [EmptyState('Find people', tr('Type at least 3 letters of a name or username.'), icon: 's03/users')];
    }
    final items = vm.suggestions;
    // Chạm một cái là tìm luôn, khỏi gõ.
    final quick = [
      if (vm.showsDeals) ...[
        SelectChip('Coffee nearby', false, () => vm.quickSearch('cà phê'), icon: 't/coffee'),
        SelectChip('Milk tea', false, () => vm.quickSearch('trà sữa'), icon: 't/milk_tea'),
      ],
      if (vm.showsEventTypes) ...[
        SelectChip('Basketball', false, () => vm.quickSearch('bóng rổ'), icon: 't/basketball'),
        SelectChip('Badminton', false, () => vm.quickSearch('cầu lông'), icon: 't/badminton'),
      ],
    ];
    final header = [const T('Quick search', 15, Z.navy, w: bold), gap(8), Wrap(spacing: 8, runSpacing: 8, children: quick), gap(16)];
    if (vm.nearby == null) return [...header, const SkeletonList(rows: 3)];
    if (items.isEmpty) return [...header, EmptyState('Nothing nearby yet', tr('Search by name, or pick a longer distance.'), icon: 's03/search')];
    return [
      ...header,
      const T('Near you', 15, Z.navy, w: bold),
      gap(8),
      for (final h in items) ...[_HitRow(h), gap(8)],
    ];
  }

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
                        Expanded(child: Col([T(u.user.displayName, 14, Z.navy, w: bold), T('@${u.user.username}', 12, Z.secondary)])),
                        Tag(tr('Person')),
                      ], gap: 12, fill: true),
                    ),
                  if (vm.idle) ..._suggestions(),
                  for (final h in vm.results ?? const <SearchHit>[]) ...[_HitRow(h), gap(8)],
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

/// Một cửa hàng hoặc sự kiện: bấm để mở trang chi tiết, nút ghim để xem trên bản đồ.
class _HitRow extends StatelessWidget {
  const _HitRow(this.h);
  final SearchHit h;

  @override
  Widget build(BuildContext context) {
    final shop = h.type == 'SHOP';
    return Bx(
      w: double.infinity,
      minH: 64,
      r: 16,
      bg: Z.white,
      border: Z.line,
      pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: () => Nav.go(shop ? ShopDetailRoute(h.id) : EventDetailRoute(h.id)),
      child: Rw([
        PlaceThumb(
          icon: shop ? shopTopicIcon(h.tags) : eventTopicIcon(h.type, h.tags),
          size: 44,
          photo: smallPhoto(h.thumbUrl, h.coverUrl),
          round: !shop,
          gradient: shop ? shopGradient : eventGradient(h.type),
        ),
        Expanded(
          child: Col([
            T(h.name ?? h.title ?? '', 14, Z.navy, w: bold, maxLines: 1),
            T([if (h.distanceM != null) Time.distance(h.distanceM), ?(h.address ?? h.placeName)].join(' · '), 12, Z.secondary, maxLines: 1),
          ], gap: 2),
        ),
        Semantics(
          button: true,
          label: tr('View on map'),
          child: Bx(
            w: 44,
            h: 44,
            align: Alignment.center,
            onTap: () => showOnMap(LatLon(h.latitude, h.longitude)),
            child: const Bx(w: 36, h: 36, circle: true, bg: Z.lavender, align: Alignment.center, child: Svg('s09/map_pin', w: 18, h: 18, tint: Z.purple)),
          ),
        ),
      ], gap: 12, fill: true),
    );
  }
}

/// Bộ lọc của màn Tìm kiếm: một hàng chip cuộn ngang. Chip đầu là khoảng cách (mở thanh trượt), rồi "Có ưu đãi" và
/// loại sự kiện; đang lọc thì có thêm chip xoá bộ lọc.
class _Filters extends StatelessWidget {
  const _Filters(this.vm);
  final SearchViewModel vm;

  static const _typeLabels = {'SPORTS': 'Sports', 'STUDY': 'Study', 'EVENT': 'Event', 'OTHER': 'Other'};

  @override
  Widget build(BuildContext context) {
    final km = vm.radiusKm;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Rw([
        SelectChip('${km == null ? tr('Distance') : '≤ $km km'} ▾', km != null, () => _showDistance(vm), icon: 's09/map_pin'),
        if (vm.showsDeals) SelectChip('With a deal', vm.dealsOnly, vm.toggleDeals, icon: 's08/zap'),
        if (vm.showsEventTypes)
          for (final t in searchEventTypes)
            SelectChip(_typeLabels[t]!, vm.eventTypes.contains(t), () => vm.toggleEventType(t), icon: eventTypeIcon(t)),
        if (vm.filtersActive)
          Bx(
            minH: 40,
            pad: const EdgeInsets.symmetric(horizontal: 8),
            align: Alignment.center,
            onTap: vm.clearFilters,
            child: const T('Clear filters', 13, Z.coral, w: semiBold),
          ),
      ], gap: 8),
    );
  }
}

/// Sheet chọn khoảng cách; kéo tới đâu lọc tới đó.
Future<void> _showDistance(SearchViewModel vm) => showSheet<void>((context, _) => ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        // Nấc cuối của thanh trượt là "mọi khoảng cách".
        const any = SearchViewModel.maxRadiusKm + 1;
        final km = vm.radiusKm;
        return Col([
          Rw([
            const Expanded(child: T('Distance', 20, Z.navy, w: extraBold)),
            T(km == null ? tr('Any distance') : '≤ $km km', 14, Z.secondary, w: semiBold),
          ], fill: true),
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
          PrimaryButton('Show results', () => closeSheet(context)),
        ], gap: 12, fill: true);
      },
    ));
