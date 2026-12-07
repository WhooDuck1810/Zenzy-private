import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Loại sự kiện lọc được trên bản đồ.
const mapEventTypes = ['SPORTS', 'STUDY', 'EVENT', 'OTHER'];

/// Bộ lọc của bản đồ (nút lọc cạnh ô tìm kiếm). [eventTypes] rỗng là mọi loại sự kiện.
class MapFilters {
  const MapFilters({
    this.friends = true,
    this.events = true,
    this.shops = true,
    this.eventTypes = const {},
    this.dealsOnly = false,
    this.radiusKm = defaultRadiusKm,
    this.personalized = false,
  });

  static const defaultRadiusKm = 5;
  static const minRadiusKm = 1;
  static const maxRadiusKm = 10;

  final bool friends;
  final bool events;
  final bool shops;
  final Set<String> eventTypes;

  /// Chỉ cửa hàng đang có flash deal.
  final bool dealsOnly;
  final int radiusKm;

  /// "Theo sở thích của tôi": server chỉ trả sự kiện và cửa hàng hợp sở thích.
  final bool personalized;

  /// Số bộ lọc khác mặc định (huy hiệu trên nút lọc).
  int get activeCount =>
      [!friends, !events, !shops, eventTypes.isNotEmpty, dealsOnly, radiusKm != defaultRadiusKm, personalized].where((x) => x).length;

  bool get isDefault => activeCount == 0;

  /// Hai bộ lọc cần cùng một lần tải từ server (bán kính và sở thích lọc ở server; phần còn lại lọc trên máy).
  bool sameQuery(MapFilters o) => radiusKm == o.radiusKm && personalized == o.personalized;

  MapFilters copyWith({bool? friends, bool? events, bool? shops, Set<String>? eventTypes, bool? dealsOnly, int? radiusKm, bool? personalized}) =>
      MapFilters(
        friends: friends ?? this.friends,
        events: events ?? this.events,
        shops: shops ?? this.shops,
        eventTypes: eventTypes ?? this.eventTypes,
        dealsOnly: dealsOnly ?? this.dealsOnly,
        radiusKm: (radiusKm ?? this.radiusKm).clamp(minRadiusKm, maxRadiusKm),
        personalized: personalized ?? this.personalized,
      );

  Map<String, dynamic> toJson() => {
        'friends': friends,
        'events': events,
        'shops': shops,
        'event_types': (eventTypes.toList()..sort()),
        'deals_only': dealsOnly,
        'radius_km': radiusKm,
        'personalized': personalized,
      };

  factory MapFilters.fromJson(Map<String, dynamic> j) {
    bool b(String k, bool d) => j[k] is bool ? j[k] as bool : d;
    final types = j['event_types'];
    final r = j['radius_km'];
    return MapFilters(
      friends: b('friends', true),
      events: b('events', true),
      shops: b('shops', true),
      eventTypes: {if (types is List) for (final t in types) if (mapEventTypes.contains(t)) t as String},
      dealsOnly: b('deals_only', false),
      radiusKm: (r is num ? r.round() : defaultRadiusKm).clamp(minRadiusKm, maxRadiusKm),
      personalized: b('personalized', false),
    );
  }
}

/// Nơi giữ bộ lọc giữa các lần mở app.
abstract interface class MapFilterStorage {
  Future<MapFilters?> load();
  Future<void> save(MapFilters f);
}

/// Nơi nhớ thẻ gợi ý "lọc theo sở thích" được tạm ẩn tới khi nào.
abstract interface class CrowdHintStorage {
  Future<DateTime?> snoozedUntil();
  Future<void> snooze(DateTime until);
}

class PrefsCrowdHintStorage implements CrowdHintStorage {
  const PrefsCrowdHintStorage();
  static const _key = 'crowd_hint_until';

  @override
  Future<DateTime?> snoozedUntil() async {
    try {
      return DateTime.tryParse((await SharedPreferences.getInstance()).getString(_key) ?? '');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> snooze(DateTime until) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, until.toIso8601String());
    } catch (_) {}
  }
}

/// Lưu bộ lọc trong SharedPreferences của máy.
class PrefsMapFilterStorage implements MapFilterStorage {
  const PrefsMapFilterStorage();
  static const _key = 'map_filters';

  @override
  Future<MapFilters?> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw == null) return null;
      final j = jsonDecode(raw);
      return j is Map<String, dynamic> ? MapFilters.fromJson(j) : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(MapFilters f) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(f.toJson()));
    } catch (_) {}
  }
}
