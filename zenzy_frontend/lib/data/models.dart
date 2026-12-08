// Dạng dữ liệu của Zenzy API (zenzy_backend/docs/API.md). Tên trường theo JSON (snake_case).
// Thời gian là chuỗi ISO-8601 UTC; xem Time để hiển thị theo múi giờ thiết bị (NFR-19).

typedef Json = Map<String, dynamic>;

Json asJson(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Json> asJsonList(dynamic v) => v is List ? [for (final e in v) asJson(e)] : <Json>[];
String str(dynamic v, [String d = '']) => v == null ? d : v.toString();
String? strOrNull(dynamic v) => v?.toString();
int intOf(dynamic v, [int d = 0]) => v is num ? v.toInt() : int.tryParse(str(v)) ?? d;
int? intOrNull(dynamic v) => v is num ? v.toInt() : null;
double dbl(dynamic v, [double d = 0]) => v is num ? v.toDouble() : double.tryParse(str(v)) ?? d;
double? dblOrNull(dynamic v) => v is num ? v.toDouble() : null;
bool boolOf(dynamic v, [bool d = false]) => v is bool ? v : d;
List<String> strList(dynamic v) => v is List ? [for (final e in v) e.toString()] : const <String>[];

class PublicUser {
  const PublicUser({required this.id, required this.username, required this.displayName, this.avatarUrl});
  final String id;
  final String username;
  final String displayName;
  final String? avatarUrl;

  factory PublicUser.fromJson(Json j) => PublicUser(
        id: str(j['id']),
        username: str(j['username']),
        displayName: str(j['display_name'], str(j['username'])),
        avatarUrl: strOrNull(j['avatar_url']),
      );

  PublicUser copyWith({String? displayName, String? avatarUrl, bool clearAvatar = false}) => PublicUser(
        id: id,
        username: username,
        displayName: displayName ?? this.displayName,
        avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      );
}

PublicUser? userOrNull(dynamic v) => v is Map ? PublicUser.fromJson(asJson(v)) : null;

class Tokens {
  const Tokens(this.accessToken, this.refreshToken);
  final String accessToken;
  final String refreshToken;
  factory Tokens.fromJson(Json j) => Tokens(str(j['access_token']), str(j['refresh_token']));
}

class Me {
  const Me({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.bio = '',
    this.role = 'USER',
    this.dateOfBirth = '',
    this.guardianConsent = false,
    this.hasPassword = true,
    this.email,
    this.friendsCount = 0,
    this.eventsJoined = 0,
    this.postsCount = 0,
    this.interests = const [],
  });
  final String id;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String bio;
  final String role;
  final String dateOfBirth;
  final bool guardianConsent;
  final bool hasPassword;
  /// Email nhận mã quên mật khẩu; null nếu chưa thêm.
  final String? email;
  final int friendsCount;
  final int eventsJoined;
  final int postsCount;

  /// Mã sở thích (`football`, `coffee`...), xem `lib/features/interests/interests.dart`.
  final List<String> interests;

  PublicUser asPublic() => PublicUser(id: id, username: username, displayName: displayName, avatarUrl: avatarUrl);

  factory Me.fromJson(Json j) => Me(
        id: str(j['id']),
        username: str(j['username']),
        displayName: str(j['display_name'], str(j['username'])),
        avatarUrl: strOrNull(j['avatar_url']),
        bio: str(j['bio']),
        role: str(j['role'], 'USER'),
        dateOfBirth: str(j['date_of_birth']),
        guardianConsent: boolOf(j['guardian_consent']),
        hasPassword: boolOf(j['has_password'], true),
        email: strOrNull(j['email']),
        friendsCount: intOf(j['friends_count']),
        eventsJoined: intOf(j['events_joined']),
        postsCount: intOf(j['posts_count']),
        interests: strList(j['interests']),
      );
}

/// Kết quả `POST /auth/password/forgot`: thời hạn mã và (chỉ server dev, không có SMTP) mã để thử.
/// Server trả cùng một câu trả lời dù tài khoản có tồn tại hay không, nên không có email đã che.
class ResetCodeSent {
  const ResetCodeSent(this.expiresIn, this.devCode);
  final int expiresIn;
  final String? devCode;
  factory ResetCodeSent.fromJson(Json j) => ResetCodeSent(intOf(j['expires_in'], 600), strOrNull(j['dev_code']));
}

/// Kết quả `POST /auth/register` (bước 1): đã gửi mã 6 số tới email; tài khoản chưa được tạo.
class SignupCodeSent {
  const SignupCodeSent(this.email, this.expiresIn, this.devCode);
  final String email;
  final int expiresIn;
  final String? devCode;
  factory SignupCodeSent.fromJson(Json j) => SignupCodeSent(str(j['email']), intOf(j['expires_in'], 900), strOrNull(j['dev_code']));
}

class AuthResponse {
  const AuthResponse(this.user, this.tokens);
  final Me user;
  final Tokens tokens;
  factory AuthResponse.fromJson(Json j) => AuthResponse(Me.fromJson(asJson(j['user'])), Tokens.fromJson(asJson(j['tokens'])));
}

class Privacy {
  const Privacy({
    this.ghostMode = false,
    this.sharingEnabled = false,
    this.audience = 'FRIENDS',
    this.shareUntil,
    this.precise = true,
    this.hiddenFrom = const [],
    this.guardianConsentRequired = false,
    this.discoverable = true,
  });
  final bool ghostMode;
  final bool sharingEnabled;

  /// FRIENDS | CLOSE_FRIENDS
  final String audience;
  final String? shareUntil;
  final bool precise;
  final List<String> hiddenFrom;
  final bool guardianConsentRequired;

  /// false: hidden from username prefix search (an exact username still finds the user).
  final bool discoverable;

  factory Privacy.fromJson(Json j) => Privacy(
        ghostMode: boolOf(j['ghost_mode']),
        sharingEnabled: boolOf(j['sharing_enabled']),
        audience: str(j['audience'], 'FRIENDS'),
        shareUntil: strOrNull(j['share_until']),
        precise: boolOf(j['precise'], true),
        hiddenFrom: [for (final e in (j['hidden_from'] as List? ?? const [])) e.toString()],
        guardianConsentRequired: boolOf(j['guardian_consent_required']),
        discoverable: boolOf(j['discoverable'], true),
      );
}

class MeResponse {
  const MeResponse(this.profile, this.privacy, this.notificationSettings);
  final Me profile;
  final Privacy privacy;
  final Map<String, bool> notificationSettings;
  factory MeResponse.fromJson(Json j) => MeResponse(
        Me.fromJson(asJson(j['profile'])),
        Privacy.fromJson(asJson(j['privacy'])),
        boolMap(j['notification_settings']),
      );
}

Map<String, bool> boolMap(dynamic v) => {for (final e in asJson(v).entries) e.key: e.value == true};

class UserProfile {
  const UserProfile({
    required this.user,
    this.bio = '',
    this.friendsCount = 0,
    this.eventsJoined = 0,
    this.postsCount = 0,
    this.friendshipStatus = 'NONE',
    this.friendRequestId,
    this.closeFriend = false,
  });
  final PublicUser user;
  final String bio;
  final int friendsCount;
  final int eventsJoined;
  final int postsCount;

  /// NONE, FRIENDS, PENDING_OUTGOING, PENDING_INCOMING, BLOCKED, SELF
  final String friendshipStatus;
  final String? friendRequestId;
  final bool closeFriend;

  factory UserProfile.fromJson(Json j) => UserProfile(
        user: PublicUser.fromJson(j),
        bio: str(j['bio']),
        friendsCount: intOf(j['friends_count']),
        eventsJoined: intOf(j['events_joined']),
        postsCount: intOf(j['posts_count']),
        friendshipStatus: str(j['friendship_status'], 'NONE'),
        friendRequestId: strOrNull(j['friend_request_id']),
        closeFriend: boolOf(j['close_friend']),
      );
}

class FriendItem {
  const FriendItem({required this.requestId, required this.user, required this.status, this.direction, this.closeFriend = false});
  final String requestId;
  final PublicUser user;
  final String status;

  /// INCOMING | OUTGOING
  final String? direction;
  final bool closeFriend;
  factory FriendItem.fromJson(Json j) => FriendItem(
        requestId: str(j['request_id']),
        user: PublicUser.fromJson(asJson(j['user'])),
        status: str(j['status']),
        direction: strOrNull(j['direction']),
        closeFriend: boolOf(j['close_friend']),
      );
}

class BlockItem {
  const BlockItem(this.user);
  final PublicUser user;
  factory BlockItem.fromJson(Json j) => BlockItem(PublicUser.fromJson(asJson(j['user'])));
}

class FriendLocation {
  const FriendLocation({required this.user, required this.latitude, required this.longitude, required this.updatedAt});
  final PublicUser user;
  final double latitude;
  final double longitude;
  final String updatedAt;
  factory FriendLocation.fromJson(Json j) => FriendLocation(
        user: PublicUser.fromJson(asJson(j['user'])),
        latitude: dbl(j['latitude']),
        longitude: dbl(j['longitude']),
        updatedAt: str(j['updated_at']),
      );
  FriendLocation moved(double lat, double lng, String at) =>
      FriendLocation(user: user, latitude: lat, longitude: lng, updatedAt: at);
}

class Event {
  const Event({
    required this.id,
    required this.hostId,
    required this.title,
    required this.type,
    this.description = '',
    required this.latitude,
    required this.longitude,
    this.placeName = '',
    required this.startTime,
    required this.endTime,
    this.isLive = false,
    this.maxParticipants,
    this.participantsCount = 0,
    this.spotsLeft,
    this.audience = 'EVERYONE',
    this.status = 'OPEN',
    this.host,
    this.myStatus,
    this.conversationId,
    this.cancelReason,
    this.pendingRequests = 0,
    this.tags = const [],
    this.coverUrl,
    this.thumbUrl,
  });
  final String id;
  final String hostId;
  final String title;

  /// EVENT | SPORTS | STUDY | OTHER
  final String type;
  final String description;
  final double latitude;
  final double longitude;
  final String placeName;
  final String startTime;
  final String endTime;
  final bool isLive;
  final int? maxParticipants;
  final int participantsCount;
  final int? spotsLeft;
  final String audience;

  /// OPEN | FULL | CANCELLED | ENDED | HIDDEN | REMOVED
  final String status;
  final PublicUser? host;

  /// HOST | PENDING | APPROVED | REJECTED | KICKED | null
  final String? myStatus;
  final String? conversationId;
  final String? cancelReason;
  final int pendingRequests;

  /// Sở thích mà tiêu đề và mô tả khớp (server tính).
  final List<String> tags;

  /// Ảnh sự kiện, và bản thu nhỏ cho ghim bản đồ.
  final String? coverUrl;
  final String? thumbUrl;

  factory Event.fromJson(Json j) => Event(
        id: str(j['id']),
        hostId: str(j['host_id']),
        coverUrl: strOrNull(j['cover_url']),
        thumbUrl: strOrNull(j['thumb_url']),
        title: str(j['title']),
        type: str(j['type'], 'EVENT'),
        description: str(j['description']),
        latitude: dbl(j['latitude']),
        longitude: dbl(j['longitude']),
        placeName: str(j['place_name']),
        startTime: str(j['start_time']),
        endTime: str(j['end_time']),
        isLive: boolOf(j['is_live']),
        maxParticipants: intOrNull(j['max_participants']),
        participantsCount: intOf(j['participants_count']),
        spotsLeft: intOrNull(j['spots_left']),
        audience: str(j['audience'], 'EVERYONE'),
        status: str(j['status'], 'OPEN'),
        host: userOrNull(j['host']),
        myStatus: strOrNull(j['my_status']),
        conversationId: strOrNull(j['conversation_id']),
        cancelReason: strOrNull(j['cancel_reason']),
        pendingRequests: intOf(j['pending_requests']),
        tags: strList(j['tags']),
      );
}

class Participant {
  const Participant({required this.requestId, required this.user, required this.status, this.requestedAt});
  final String requestId;
  final PublicUser user;
  final String status;
  final String? requestedAt;
  factory Participant.fromJson(Json j) => Participant(
        requestId: str(j['request_id']),
        user: PublicUser.fromJson(asJson(j['user'])),
        status: str(j['status']),
        requestedAt: strOrNull(j['requested_at']),
      );
}

class MyEvents {
  const MyEvents(this.hosted, this.joined);
  final List<Event> hosted;
  final List<Event> joined;
  factory MyEvents.fromJson(Json j) => MyEvents(
        [for (final e in asJsonList(j['hosted'])) Event.fromJson(e)],
        [for (final e in asJsonList(j['joined'])) Event.fromJson(e)],
      );
}

class Deal {
  const Deal({
    required this.id,
    required this.shopId,
    required this.title,
    required this.discount,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.remainingSeconds = 0,
  });
  final String id;
  final String shopId;
  final String title;
  final String discount;
  final String startTime;
  final String endTime;
  final String status;
  final int remainingSeconds;
  factory Deal.fromJson(Json j) => Deal(
        id: str(j['id']),
        shopId: str(j['shop_id']),
        title: str(j['title']),
        discount: str(j['discount']),
        startTime: str(j['start_time']),
        endTime: str(j['end_time']),
        status: str(j['status']),
        remainingSeconds: intOf(j['remaining_seconds']),
      );
}

class MenuItem {
  const MenuItem(this.name, this.price, this.photoUrl);
  final String name;
  final double price;
  final String? photoUrl;
  factory MenuItem.fromJson(Json j) => MenuItem(str(j['name']), dbl(j['price']), strOrNull(j['photo_url']));
}

class Shop {
  const Shop({
    required this.id,
    required this.name,
    this.address = '',
    required this.latitude,
    required this.longitude,
    this.hours = '',
    this.coverUrl,
    this.thumbUrl,
    this.hasActiveDeal = false,
    this.activeDeal,
    this.description = '',
    this.menu = const [],
    this.status = 'APPROVED',
    this.isOwner = false,
    this.rejectReason,
    this.ratingAverage,
    this.ratingCount = 0,
    this.tags = const [],
    this.topics = const [],
  });
  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final String hours;
  final String? coverUrl;

  /// Bản thu nhỏ của ảnh bìa, cho ghim bản đồ.
  final String? thumbUrl;
  final bool hasActiveDeal;
  final Deal? activeDeal;
  final String description;
  final List<MenuItem> menu;

  /// PENDING | APPROVED | REJECTED
  final String status;
  final bool isOwner;
  final String? rejectReason;

  /// Số sao trung bình (1 chữ số thập phân) của các đánh giá đang hiện; null khi chưa có đánh giá.
  final double? ratingAverage;
  final int ratingCount;

  /// Chủ đề của quán: [topics] nếu chủ quán đã chọn, không thì server đoán từ tên, mô tả và thực đơn.
  final List<String> tags;

  /// Chủ đề do chủ quán chọn (chỉ có ở chi tiết và "Cửa hàng của tôi").
  final List<String> topics;

  factory Shop.fromJson(Json j) => Shop(
        id: str(j['id']),
        name: str(j['name']),
        address: str(j['address']),
        latitude: dbl(j['latitude']),
        longitude: dbl(j['longitude']),
        hours: str(j['hours']),
        coverUrl: strOrNull(j['cover_url']),
        thumbUrl: strOrNull(j['thumb_url']),
        hasActiveDeal: boolOf(j['has_active_deal']),
        activeDeal: j['active_deal'] is Map ? Deal.fromJson(asJson(j['active_deal'])) : null,
        description: str(j['description']),
        menu: [for (final m in asJsonList(j['menu'])) MenuItem.fromJson(m)],
        status: str(j['status'], 'APPROVED'),
        isOwner: boolOf(j['is_owner']),
        rejectReason: strOrNull(j['reject_reason']),
        ratingAverage: dblOrNull(asJson(j['rating'])['average']),
        ratingCount: intOf(asJson(j['rating'])['count']),
        tags: strList(j['tags']),
        topics: strList(j['topics']),
      );
}

/// Một đánh giá cửa hàng (1–5 sao và lời nhận xét, mỗi người một đánh giá cho mỗi cửa hàng).
class Review {
  const Review({
    required this.id,
    required this.shopId,
    this.user,
    required this.rating,
    this.text = '',
    this.isMine = false,
    this.status = 'VISIBLE',
    this.removedReason,
    this.createdAt = '',
    this.updatedAt = '',
  });
  final String id;
  final String shopId;
  final PublicUser? user;
  final int rating;
  final String text;
  final bool isMine;

  /// VISIBLE | PENDING (chờ admin duyệt, chỉ tác giả thấy) | REMOVED (admin đã gỡ)
  final String status;
  final String? removedReason;
  final String createdAt;
  final String updatedAt;

  factory Review.fromJson(Json j) => Review(
        id: str(j['id']),
        shopId: str(j['shop_id']),
        user: userOrNull(j['user']),
        rating: intOf(j['rating'], 5),
        text: str(j['text']),
        isMine: boolOf(j['is_mine']),
        status: str(j['status'], 'VISIBLE'),
        removedReason: strOrNull(j['removed_reason']),
        createdAt: str(j['created_at']),
        updatedAt: str(j['updated_at']),
      );
}

/// `GET /shops/{id}/reviews`: tóm tắt số sao, đánh giá của chính mình và một trang đánh giá của người khác.
class ReviewPage {
  const ReviewPage({this.average, this.count = 0, this.byStar = const {}, this.canReview = false, this.mine, this.items = const [], this.nextCursor});
  final double? average;
  final int count;

  /// Số đánh giá theo số sao, khoá 1..5.
  final Map<int, int> byStar;
  final bool canReview;
  final Review? mine;
  final List<Review> items;
  final String? nextCursor;

  factory ReviewPage.fromJson(Json j) {
    final summary = asJson(j['summary']);
    final stars = asJson(summary['by_star']);
    return ReviewPage(
      average: dblOrNull(summary['average']),
      count: intOf(summary['count']),
      byStar: {for (var k = 1; k <= 5; k++) k: intOf(stars['$k'])},
      canReview: boolOf(j['can_review']),
      mine: j['mine'] is Map ? Review.fromJson(asJson(j['mine'])) : null,
      items: [for (final r in asJsonList(j['items'])) Review.fromJson(r)],
      nextCursor: strOrNull(j['next_cursor']),
    );
  }

  ReviewPage copyWith({List<Review>? items, String? nextCursor, Review? mine, bool clearMine = false}) => ReviewPage(
        average: average,
        count: count,
        byStar: byStar,
        canReview: canReview,
        mine: clearMine ? null : (mine ?? this.mine),
        items: items ?? this.items,
        nextCursor: nextCursor,
      );
}

class Nearby {
  const Nearby({this.friends = const [], this.events = const [], this.shops = const [], this.personalized = false, this.hiddenCount = 0});
  final List<FriendLocation> friends;
  final List<Event> events;
  final List<Shop> shops;

  /// Server đã lọc sự kiện và cửa hàng theo sở thích; [hiddenCount] là số mục bị bỏ ra.
  final bool personalized;
  final int hiddenCount;
  factory Nearby.fromJson(Json j) => Nearby(
        friends: [for (final f in asJsonList(j['friends'])) FriendLocation.fromJson(f)],
        events: [for (final e in asJsonList(j['events'])) Event.fromJson(e)],
        shops: [for (final s in asJsonList(j['shops'])) Shop.fromJson(s)],
        personalized: boolOf(j['personalized']),
        hiddenCount: intOf(j['hidden_count']),
      );
  Nearby copyWith({List<FriendLocation>? friends}) =>
      Nearby(friends: friends ?? this.friends, events: events, shops: shops, personalized: personalized, hiddenCount: hiddenCount);
}

class SearchHit {
  const SearchHit({
    required this.type,
    this.distanceM,
    required this.id,
    this.name,
    this.title,
    this.address,
    this.placeName,
    required this.latitude,
    required this.longitude,
    this.coverUrl,
    this.thumbUrl,
    this.tags = const [],
  });

  /// SHOP, hoặc loại sự kiện (EVENT | SPORTS | STUDY | OTHER).
  final String type;
  final double? distanceM;
  final String id;
  final String? name;
  final String? title;
  final String? address;
  final String? placeName;
  final double latitude;
  final double longitude;
  final String? coverUrl;
  final String? thumbUrl;

  /// Chủ đề (mã sở thích), để chọn biểu tượng.
  final List<String> tags;
  factory SearchHit.fromJson(Json j) => SearchHit(
        type: str(j['type']),
        distanceM: dblOrNull(j['distance_m']),
        id: str(j['id']),
        name: strOrNull(j['name']),
        title: strOrNull(j['title']),
        address: strOrNull(j['address']),
        placeName: strOrNull(j['place_name']),
        latitude: dbl(j['latitude']),
        longitude: dbl(j['longitude']),
        coverUrl: strOrNull(j['cover_url']),
        thumbUrl: strOrNull(j['thumb_url']),
        tags: strList(j['tags']),
      );
}

class Post {
  const Post({
    required this.id,
    this.author,
    this.text = '',
    this.photoUrls = const [],
    this.placeName,
    this.latitude,
    this.longitude,
    this.likeCount = 0,
    this.commentCount = 0,
    this.likedByMe = false,
    this.savedByMe = false,
    this.isMine = false,
    this.status = 'ACTIVE',
    required this.createdAt,
  });
  final String id;
  final PublicUser? author;
  final String text;
  final List<String> photoUrls;
  final String? placeName;

  /// Nơi đăng bài (người lạ chỉ nhận vị trí làm tròn ~100 m); null khi bài không gắn vị trí.
  final double? latitude;
  final double? longitude;
  final int likeCount;
  final int commentCount;
  final bool likedByMe;
  final bool savedByMe;
  final bool isMine;

  /// ACTIVE, or HIDDEN while it waits for an admin (only the author ever gets a HIDDEN post).
  final String status;
  final String createdAt;

  bool get waitingForReview => status == 'HIDDEN';

  factory Post.fromJson(Json j) => Post(
        id: str(j['id']),
        author: userOrNull(j['author']),
        text: str(j['text']),
        photoUrls: [for (final u in (j['photo_urls'] as List? ?? const [])) u.toString()],
        placeName: strOrNull(j['place_name']),
        latitude: dblOrNull(j['latitude']),
        longitude: dblOrNull(j['longitude']),
        likeCount: intOf(j['like_count']),
        commentCount: intOf(j['comment_count']),
        likedByMe: boolOf(j['liked_by_me']),
        savedByMe: boolOf(j['saved_by_me']),
        isMine: boolOf(j['is_mine']),
        status: strOrNull(j['status']) ?? 'ACTIVE',
        createdAt: str(j['created_at']),
      );

  Post copyWith({bool? likedByMe, int? likeCount, bool? savedByMe, int? commentCount, String? text}) => Post(
        id: id,
        author: author,
        text: text ?? this.text,
        photoUrls: photoUrls,
        placeName: placeName,
        latitude: latitude,
        longitude: longitude,
        likeCount: likeCount ?? this.likeCount,
        commentCount: commentCount ?? this.commentCount,
        likedByMe: likedByMe ?? this.likedByMe,
        savedByMe: savedByMe ?? this.savedByMe,
        isMine: isMine,
        status: status,
        createdAt: createdAt,
      );
}

class Comment {
  const Comment({required this.id, this.author, required this.text, required this.createdAt});
  final String id;
  final PublicUser? author;
  final String text;
  final String createdAt;
  factory Comment.fromJson(Json j) =>
      Comment(id: str(j['id']), author: userOrNull(j['author']), text: str(j['text']), createdAt: str(j['created_at']));
}

class LastMessage {
  const LastMessage(this.senderId, this.content, this.createdAt);
  final String senderId;
  final String content;
  final String createdAt;
  factory LastMessage.fromJson(Json j) => LastMessage(str(j['sender_id']), str(j['content']), str(j['created_at']));
}

class Conversation {
  const Conversation({
    required this.id,
    required this.type,
    this.name,
    this.otherUser,
    this.eventId,
    this.memberCount = 2,
    this.lastMessage,
    this.unreadCount = 0,
    this.muted = false,
    this.updatedAt,
  });
  final String id;

  /// DIRECT | GROUP | EVENT
  final String type;
  final String? name;
  final PublicUser? otherUser;
  final String? eventId;
  final int memberCount;
  final LastMessage? lastMessage;
  final int unreadCount;
  final bool muted;
  final String? updatedAt;

  factory Conversation.fromJson(Json j) => Conversation(
        id: str(j['id']),
        type: str(j['type'], 'DIRECT'),
        name: strOrNull(j['name']),
        otherUser: userOrNull(j['other_user']),
        eventId: strOrNull(j['event_id']),
        memberCount: intOf(j['member_count'], 2),
        lastMessage: j['last_message'] is Map ? LastMessage.fromJson(asJson(j['last_message'])) : null,
        unreadCount: intOf(j['unread_count']),
        muted: boolOf(j['muted']),
        updatedAt: strOrNull(j['updated_at']),
      );
}

class Message {
  const Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.content,
    required this.createdAt,
    this.pending = false,
  });
  final String id;
  final String conversationId;
  final String senderId;
  final String content;
  final String createdAt;

  /// Chỉ ở client: tin còn nằm trong hàng đợi offline (NFR-06).
  final bool pending;

  factory Message.fromJson(Json j) => Message(
        id: str(j['id']),
        conversationId: str(j['conversation_id']),
        senderId: str(j['sender_id']),
        content: str(j['content']),
        createdAt: str(j['created_at']),
      );
}

class AppNotification {
  const AppNotification({required this.id, required this.type, this.payload = const {}, this.readAt, required this.createdAt});
  final String id;
  final String type;
  final Json payload;
  final String? readAt;
  final String createdAt;

  factory AppNotification.fromJson(Json j) => AppNotification(
        id: str(j['id']),
        type: str(j['type']),
        payload: asJson(j['payload']),
        readAt: strOrNull(j['read_at']),
        createdAt: str(j['created_at']),
      );

  String get message => strOrNull(payload['message']) ?? type;
  String? field(String key) => payload[key]?.toString();
  AppNotification markRead() => AppNotification(id: id, type: type, payload: payload, readAt: createdAt, createdAt: createdAt);
}

class Paged<T> {
  const Paged(this.items, this.nextCursor);
  final List<T> items;
  final String? nextCursor;
  static Paged<T> fromJson<T>(Json j, T Function(Json) item) =>
      Paged<T>([for (final e in asJsonList(j['items'])) item(e)], strOrNull(j['next_cursor']));
}

class NotificationPage {
  const NotificationPage(this.items, this.unreadCount);
  final List<AppNotification> items;
  final int unreadCount;
  factory NotificationPage.fromJson(Json j) =>
      NotificationPage([for (final e in asJsonList(j['items'])) AppNotification.fromJson(e)], intOf(j['unread_count']));
  NotificationPage withItems(List<AppNotification> items) => NotificationPage(items, unreadCount);
}

class MessagePage {
  const MessagePage(this.items, this.nextBefore);
  final List<Message> items;
  final String? nextBefore;
  factory MessagePage.fromJson(Json j) =>
      MessagePage([for (final e in asJsonList(j['items'])) Message.fromJson(e)], strOrNull(j['next_before']));
}

class UploadTicket {
  const UploadTicket(this.uploadUrl, this.fields, this.publicUrl);
  final String uploadUrl;
  final Map<String, String> fields;
  final String publicUrl;
  factory UploadTicket.fromJson(Json j) => UploadTicket(
        str(j['upload_url']),
        {for (final e in asJson(j['fields']).entries) e.key: e.value.toString()},
        str(j['public_url']),
      );
}

class ReportResult {
  const ReportResult(this.created);
  final bool created;
  factory ReportResult.fromJson(Json j) => ReportResult(boolOf(j['created']));
}
