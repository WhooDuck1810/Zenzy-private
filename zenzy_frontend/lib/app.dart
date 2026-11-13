import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/session.dart';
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
  @override
  void initState() {
    super.initState();
    // Phiên kết thúc (refresh token hết hạn, đăng xuất...) thì quay về màn đăng nhập.
    app.loggedOutTick.addListener(_loggedOut);
  }

  @override
  void dispose() {
    app.loggedOutTick.removeListener(_loggedOut);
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
            builder: (context, child) => PhoneFrame(child: Builder(builder: (context) => DesignScale.wrap(context, child))),
            onGenerateRoute: (s) => Nav.page(Nav.initial(s.name ?? '/')),
            onGenerateInitialRoutes: (name) => [Nav.page(Nav.initial(const String.fromEnvironment('START_ROUTE').isNotEmpty
                ? const String.fromEnvironment('START_ROUTE')
                : name))],
          ),
        ),
      );
}
