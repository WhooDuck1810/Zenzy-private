import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/session.dart';
import 'features/notifications/view/notification_banner.dart';
import 'features/notifications/view/notification_style.dart';
import 'features/notifications/viewmodel/notification_alerts.dart';
import 'ui/design/design.dart';
import 'ui/design/phone_frame.dart';
import 'ui/i18n.dart';
import 'ui/nav.dart';

/// Gốc của app: điều hướng, đổi ngôn ngữ và scale thiết kế 402px.
class ZenzyApp extends StatefulWidget {
  const ZenzyApp({super.key});
  @override
  State<ZenzyApp> createState() => _ZenzyAppState();
}

class _ZenzyAppState extends State<ZenzyApp> {
  late final AppLifecycleListener _lifecycle;
  late final NotificationAlerts _alerts;

  @override
  void initState() {
    super.initState();
    // Phiên kết thúc (refresh token hết hạn, đăng xuất...) thì quay về màn đăng nhập.
    app.loggedOutTick.addListener(_loggedOut);
    app.openTarget = openFromNotification;
    _lifecycle = AppLifecycleListener(
      onResume: app.appResumed,
      onShow: app.appResumed,
      onHide: app.appPaused,
      onPause: app.appPaused,
    );
    // Thông báo mới khi app đang chạy: banner gọn lúc đang dùng, thông báo hệ thống lúc ở nền (UC-22).
    _alerts = NotificationAlerts(
      events: app.realtime.events,
      myId: () => app.myId,
      activeConversation: () => app.activeConversation,
      isMuted: app.chat.mutedIds.contains,
      typeEnabled: app.notifications.enabled,
      inForeground: () => app.foreground,
      onNotificationsScreen: () => app.viewingNotifications(),
      showBanner: (a) => showNotificationBanner(a, onTap: () => app.openNotification(a.data)),
      showSystem: (a) => app.push.show(a.systemId, a.sender ?? tr(notificationTitle(a.type)), a.body, a.data),
    );
    // App được mở bằng cách bấm một thông báo lúc đang tắt hẳn: mở đúng màn hình sau khung hình đầu.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final data = await app.push.launchData();
      if (data != null) app.openNotification(data);
    });
  }

  @override
  void dispose() {
    app.loggedOutTick.removeListener(_loggedOut);
    _lifecycle.dispose();
    _alerts.dispose();
    super.dispose();
  }

  void _loggedOut() {
    if (Nav.key.currentState != null) Nav.root(const LoginRoute());
  }

  @override
  Widget build(BuildContext context) => LanguageScope(
        child: ListenableBuilder(
          listenable: I18n.instance,
          builder: (context, _) => MaterialApp(
            title: 'Zenzy',
            debugShowCheckedModeBanner: false,
            navigatorKey: Nav.key,
            locale: Locale(I18n.instance.vietnamese ? 'vi' : 'en'),
            supportedLocales: const [Locale('en'), Locale('vi')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(
              fontFamily: inter,
              scaffoldBackgroundColor: Z.canvas,
              colorScheme: ColorScheme.fromSeed(seedColor: Z.coral, primary: Z.coral),
              textSelectionTheme: TextSelectionThemeData(
                cursorColor: Z.coral,
                selectionColor: alpha(Z.coral, 0.25),
                selectionHandleColor: Z.coral,
              ),
            ),
            builder: (context, child) =>
                PhoneFrame(child: Builder(builder: (context) => DesignScale.wrap(context, NotificationBannerHost(child: child ?? const SizedBox.shrink())))),
            onGenerateRoute: (s) => Nav.page(Nav.initial(s.name ?? '/')),
            onGenerateInitialRoutes: (name) => [Nav.page(Nav.initial(const String.fromEnvironment('START_ROUTE').isNotEmpty
                ? const String.fromEnvironment('START_ROUTE')
                : name))],
          ),
        ),
      );
}
