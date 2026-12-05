import 'package:flutter/foundation.dart';
import 'package:zenzy_frontend/data/api.dart';
import 'package:zenzy_frontend/data/models.dart';
import 'package:zenzy_frontend/features/friends/data/friend_repository.dart';
import 'package:zenzy_frontend/features/profile/data/user_repository.dart';
import 'package:zenzy_frontend/features/map/data/map_repository.dart';
import 'package:zenzy_frontend/features/privacy/data/privacy_repository.dart';
import 'package:zenzy_frontend/features/privacy/data/privacy_store.dart';
import 'package:zenzy_frontend/models/lat_lon.dart';
import 'package:zenzy_frontend/services/location_service.dart';

const here = LatLon(10.8, 106.7);

FriendLocation aFriend(String id, {double lat = 10.8, double lng = 106.7}) => FriendLocation(
      user: PublicUser(id: id, username: id, displayName: id.toUpperCase()),
      latitude: lat,
      longitude: lng,
      updatedAt: '2026-11-15T00:00:00Z',
    );

Event aMapEvent(String id, {bool live = false, double lat = 10.8, double lng = 106.7}) => Event(
      id: id,
      hostId: 'host',
      title: 'Event $id',
      type: 'EVENT',
      latitude: lat,
      longitude: lng,
      startTime: '2026-11-20T10:00:00.000Z',
      endTime: '2026-11-20T12:00:00.000Z',
      isLive: live,
    );

Shop aShop(String id) => Shop.fromJson({'id': id, 'name': 'Shop $id', 'address': '1 Street', 'latitude': 10.8, 'longitude': 106.7});

class FakeMapRepository implements MapRepository {
  Nearby nearbyData = const Nearby();
  bool nearbyOffline = false;
  List<SearchHit> hits = const [];
  Object? failWith;
  final calls = <String>[];

  @override
  Future<Fetched<Nearby>> nearby(double lat, double lng, {int radius = 5000, String? types, bool personalized = false}) async {
    calls.add(['nearby:$lat,$lng:$types', if (radius != 5000) 'r=$radius', if (personalized) 'personalized'].join(' '));
    final e = failWith;
    if (e != null) throw e;
    return Fetched(nearbyData, offline: nearbyOffline);
  }

  @override
  Future<List<SearchHit>> search(String q, double? lat, double? lng,
      {String? type, Set<String> eventTypes = const {}, bool dealsOnly = false, int? radius}) async {
    calls.add([
      'search:$q:$type',
      if (eventTypes.isNotEmpty) 'types=${(eventTypes.toList()..sort()).join(',')}',
      if (dealsOnly) 'deals',
      if (radius != null) 'r=$radius',
    ].join(' '));
    final e = failWith;
    if (e != null) throw e;
    return hits;
  }
}

class FakeLocationService implements LocationService {
  @override
  final ValueNotifier<LatLon?> position = ValueNotifier(null);

  @override
  LatLon center = here;

  bool permission = true;
  bool gps = true;

  /// Kết quả khi người dùng được hỏi quyền vị trí.
  bool grantOnRequest = true;
  int started = 0;

  @override
  Future<bool> hasLocationPermission() async => permission;

  @override
  Future<bool> requestLocationPermission() async => permission = grantOnRequest;

  @override
  Future<bool> gpsEnabled() async => gps;

  @override
  Future<void> startLocation() async => started++;
}

class FakePrivacyStore implements PrivacyStore {
  FakePrivacyStore([Privacy initial = const Privacy(sharingEnabled: true)]) : privacy = ValueNotifier(initial);

  @override
  final ValueNotifier<Privacy> privacy;

  @override
  void setPrivacy(Privacy p) => privacy.value = p;
}

class FakePrivacyRepository implements PrivacyRepository {
  Privacy current = const Privacy(sharingEnabled: true);

  /// Cài đặt server trả về sau lần cập nhật kế tiếp; null thì trả [current].
  Privacy? afterUpdate;
  Object? failGet;
  Object? failUpdate;
  final updates = <Map<String, dynamic>>[];

  @override
  Future<Privacy> get() async {
    final e = failGet;
    if (e != null) throw e;
    return current;
  }

  @override
  Future<Privacy> update(Map<String, dynamic> fields) async {
    updates.add(fields);
    final e = failUpdate;
    if (e != null) throw e;
    return afterUpdate ?? current;
  }
}

class FakeUserRepository implements UserRepository {
  List<UserProfile> found = const [];
  Object? failWith;
  final queries = <String>[];

  @override
  Future<UserProfile> profile(String id) => throw UnimplementedError();

  @override
  Future<List<UserProfile>> search(String username) async {
    queries.add(username);
    final e = failWith;
    if (e != null) throw e;
    return found;
  }
}

class FakeFriendRepository implements FriendRepository {
  List<FriendItem> items = const [];
  Object? failWith;

  @override
  Future<Fetched<Paged<FriendItem>>> friends([String status = 'ACCEPTED']) async {
    final e = failWith;
    if (e != null) throw e;
    return Fetched(Paged(items, null));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
