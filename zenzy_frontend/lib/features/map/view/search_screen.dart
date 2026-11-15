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
                  if (vm.noResults) EmptyState('No results', tr('Try another name or place.'), icon: 's03/search'),
                ]),
              ),
            ),
          ], fill: true, max: true),
        ),
      );
}
