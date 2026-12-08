import 'package:flutter/material.dart';

import '../data/models.dart' show SignupCodeSent;
import '../data/session.dart';
import 'design/bottom_nav.dart';
import '../features/auth/view/forgot_password_screen.dart';
import '../features/auth/view/guardian_consent_screen.dart';
import '../features/auth/view/login_screen.dart';
import '../features/auth/view/register_screen.dart';
import '../features/chat/view/conversation_screen.dart';
import '../features/chat/view/messages_screen.dart';
import '../features/chat/view/new_chat_screen.dart';
import '../features/events/view/create_event_screen.dart';
import '../features/events/view/event_detail_screen.dart';
import '../features/events/view/event_list_screen.dart';
import '../features/events/view/manage_requests_screen.dart';
import '../features/feed/view/create_post_screen.dart';
import '../features/feed/view/feed_screen.dart';
import '../features/feed/view/post_detail_screen.dart';
import '../features/interests/view/interests_screen.dart';
import '../features/map/view/home_map_screen.dart';
import '../features/map/view/nearby_screen.dart';
import '../features/map/view/search_screen.dart';
import '../features/privacy/view/privacy_screen.dart';
import '../features/friends/view/friends_screen.dart';
import '../features/notifications/view/notification_settings_screen.dart';
import '../features/notifications/view/notifications_screen.dart';
import '../features/privacy/view/blocklist_screen.dart';
import '../features/profile/view/change_password_screen.dart';
import '../features/profile/view/edit_profile_screen.dart';
import '../features/profile/view/profile_screen.dart';
import '../features/profile/view/settings_screen.dart';
import '../features/shops/view/create_flash_deal_screen.dart';
import '../features/shops/view/create_shop_screen.dart';
import '../features/shops/view/my_shop_screen.dart';
import '../features/shops/view/shop_detail_screen.dart';

/// Mọi màn hình của app (giống `Route` của app Kotlin).
sealed class AppRoute {
  const AppRoute();
  Widget build();
}

class SplashRoute extends AppRoute { const SplashRoute(); @override Widget build() => const SplashPage(); }
class LoginRoute extends AppRoute { const LoginRoute(); @override Widget build() => const LoginPage(); }
class RegisterRoute extends AppRoute { const RegisterRoute(); @override Widget build() => const RegisterPage(); }
class ForgotPasswordRoute extends AppRoute { const ForgotPasswordRoute(); @override Widget build() => const ForgotPasswordPage(); }
class VerifyEmailRoute extends AppRoute {
  const VerifyEmailRoute(this.sent, this.displayName);
  final SignupCodeSent sent;
  final String displayName;
  @override Widget build() => VerifyEmailPage(sent: sent, displayName: displayName);
}
class GoogleProfileRoute extends AppRoute {
  const GoogleProfileRoute(this.idToken, this.suggestedName);
  final String idToken;
  final String? suggestedName;
  @override Widget build() => GoogleProfilePage(idToken: idToken, suggestedName: suggestedName);
}
class GuardianConsentRoute extends AppRoute { const GuardianConsentRoute(); @override Widget build() => const GuardianConsentPage(); }

class MapRoute extends AppRoute { const MapRoute(); @override Widget build() => const HomeMapPage(); }
class NearbyRoute extends AppRoute { const NearbyRoute(); @override Widget build() => const NearbyPage(); }
class SearchRoute extends AppRoute { const SearchRoute([this.query = '']); final String query; @override Widget build() => SearchPage(query: query); }
class PrivacyRoute extends AppRoute { const PrivacyRoute(); @override Widget build() => const PrivacyPage(); }

class EventDetailRoute extends AppRoute { const EventDetailRoute(this.id); final String id; @override Widget build() => EventDetailPage(id: id); }
class EventEditorRoute extends AppRoute {
  const EventEditorRoute({this.id, this.live = true});
  final String? id;
  final bool live;
  @override Widget build() => EventEditorPage(id: id, live: live);
}
class ParticipantsRoute extends AppRoute { const ParticipantsRoute(this.eventId); final String eventId; @override Widget build() => ParticipantsPage(eventId: eventId); }
class MyEventsRoute extends AppRoute { const MyEventsRoute(); @override Widget build() => const MyEventsPage(); }

class ShopDetailRoute extends AppRoute { const ShopDetailRoute(this.id); final String id; @override Widget build() => ShopDetailPage(id: id); }
class ShopEditorRoute extends AppRoute { const ShopEditorRoute([this.id]); final String? id; @override Widget build() => ShopEditorPage(id: id); }
class MyShopsRoute extends AppRoute { const MyShopsRoute(); @override Widget build() => const MyShopsPage(); }
class DealEditorRoute extends AppRoute { const DealEditorRoute(this.shopId); final String shopId; @override Widget build() => DealEditorPage(shopId: shopId); }

class FeedRoute extends AppRoute { const FeedRoute(); @override Widget build() => const FeedPage(); }
class PostEditorRoute extends AppRoute {
  const PostEditorRoute({this.id, this.text = ''});
  final String? id;
  final String text;
  @override Widget build() => PostEditorPage(id: id, text: text);
}
class PostDetailRoute extends AppRoute { const PostDetailRoute(this.id); final String id; @override Widget build() => PostDetailPage(id: id); }

class MessagesRoute extends AppRoute { const MessagesRoute(); @override Widget build() => const MessagesPage(); }
class ConversationRoute extends AppRoute {
  const ConversationRoute(this.id, this.title, {this.eventId, this.otherUserId, this.draft = ''});
  final String id;
  final String title;
  final String? eventId;
  final String? otherUserId;

  /// Tin soạn sẵn trong ô nhập (lời rủ); người dùng tự sửa và bấm gửi.
  final String draft;
  @override Widget build() => ConversationPage(route: this);
}
class NewChatRoute extends AppRoute { const NewChatRoute({this.draft = ''}); final String draft; @override Widget build() => NewChatPage(draft: draft); }

class NotificationsRoute extends AppRoute { const NotificationsRoute(); @override Widget build() => const NotificationsPage(); }
class NotificationSettingsRoute extends AppRoute { const NotificationSettingsRoute(); @override Widget build() => const NotificationSettingsPage(); }

class ProfileRoute extends AppRoute { const ProfileRoute([this.userId]); final String? userId; @override Widget build() => ProfilePage(userId: userId); }
class EditProfileRoute extends AppRoute { const EditProfileRoute(); @override Widget build() => const EditProfilePage(); }
class FriendsRoute extends AppRoute { const FriendsRoute([this.tab = 0]); final int tab; @override Widget build() => FriendsPage(initialTab: tab); }
class BlocksRoute extends AppRoute { const BlocksRoute(); @override Widget build() => const BlocksPage(); }
class SettingsRoute extends AppRoute { const SettingsRoute(); @override Widget build() => const SettingsPage(); }
class InterestsRoute extends AppRoute { const InterestsRoute({this.onboarding = false}); final bool onboarding; @override Widget build() => InterestsPage(onboarding: onboarding); }
class ChangePasswordRoute extends AppRoute { const ChangePasswordRoute(); @override Widget build() => const ChangePasswordPage(); }

/// Ngăn xếp màn hình. Dùng [Navigator] của Flutter nên nút back hệ thống quay lại màn trước.
class Nav {
  Nav._();
  static final key = GlobalKey<NavigatorState>();
  static NavigatorState get _n => key.currentState!;

  static Route<void> page(AppRoute r) => PageRouteBuilder<void>(
        settings: RouteSettings(name: r.runtimeType.toString()),
        pageBuilder: (_, _, _) => r.build(),
        transitionDuration: const Duration(milliseconds: 160),
        reverseTransitionDuration: const Duration(milliseconds: 120),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
      );

  /// Mở màn mới; Future xong khi màn đó đóng.
  static Future<void> go(AppRoute r) => _n.push(page(r));
  static void back() => _n.maybePop();

  /// Thay cả ngăn xếp (tab, đăng nhập/đăng xuất).
  static void root(AppRoute r) => _n.pushAndRemoveUntil(page(r), (_) => false);

  /// Thay màn trên cùng (ví dụ trình soạn -> chi tiết sau khi lưu).
  static void replace(AppRoute r) => _n.pushReplacement(page(r));

  static void tab(ZTab t) => root(switch (t) {
        ZTab.map => const MapRoute(),
        ZTab.feed => const FeedRoute(),
        ZTab.chat => const MessagesRoute(),
        ZTab.profile => const ProfileRoute(),
      });

  /// Màn mở đầu: `flutter run --dart-define=START_ROUTE=/feed` hoặc
  /// `adb shell am start -n com.zenzy.zenzy_frontend/.MainActivity --es route /feed` (để chụp, debug).
  static AppRoute initial(String name) {
    if (!app.loggedIn) {
      return switch (name) {
        '/login' => const LoginRoute(),
        '/register' => const RegisterRoute(),
        '/forgot' => const ForgotPasswordRoute(),
        _ => const SplashRoute(),
      };
    }
    final parts = name.split('/').where((p) => p.isNotEmpty).toList();
    final id = parts.length > 1 ? parts[1] : '';
    return switch (parts.isEmpty ? '' : parts[0]) {
      'feed' => const FeedRoute(),
      'messages' => const MessagesRoute(),
      'new-chat' => const NewChatRoute(),
      'notifications' => const NotificationsRoute(),
      'notification-settings' => const NotificationSettingsRoute(),
      'profile' => ProfileRoute(id.isEmpty ? null : id),
      'edit-profile' => const EditProfileRoute(),
      'friends' => FriendsRoute(int.tryParse(id) ?? 0),
      'blocks' => const BlocksRoute(),
      'settings' => const SettingsRoute(),
      'password' => const ChangePasswordRoute(),
      'privacy' => const PrivacyRoute(),
      'nearby' => const NearbyRoute(),
      'search' => SearchRoute(id),
      'my-events' => const MyEventsRoute(),
      'my-shops' => const MyShopsRoute(),
      'event' => id.isEmpty ? const MapRoute() : EventDetailRoute(id),
      'new-event' => EventEditorRoute(live: id != 'scheduled'),
      'shop' => id.isEmpty ? const MapRoute() : ShopDetailRoute(id),
      'new-shop' => const ShopEditorRoute(),
      'post' => id.isEmpty ? const FeedRoute() : PostDetailRoute(id),
      'new-post' => const PostEditorRoute(),
      'consent' => const GuardianConsentRoute(),
      _ => const MapRoute(),
    };
  }
}

/// Mở màn hình mà một thông báo trỏ tới (UC-22 bước 3).
void openFromNotification(Map<String, String> data) {
  final type = data['type'];
  if (data['conversation_id'] != null) {
    Nav.go(ConversationRoute(data['conversation_id']!, 'Chat'));
  } else if (data['event_id'] != null) {
    Nav.go(EventDetailRoute(data['event_id']!));
  } else if (data['shop_id'] != null) {
    Nav.go(const MyShopsRoute());
  } else if (type == 'FRIEND_REQUEST') {
    Nav.go(const FriendsRoute(1));
  } else if (data['user_id'] != null) {
    Nav.go(ProfileRoute(data['user_id']));
  } else {
    Nav.go(const NotificationsRoute());
  }
}
