import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_state.dart';
import 'core/i18n.dart';
import 'core/scope.dart';
import 'screens/auth.dart';
import 'screens/shell.dart';
import 'ui/broken_piggy.dart';
import 'ui/keypad.dart';
import 'ui/offline.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await I18n.preload();
  final state = AppState();
  runApp(AppScope(state: state, child: const MyWalletApp()));
  state.init();
}

class MyWalletApp extends StatefulWidget {
  const MyWalletApp({super.key});
  @override
  State<MyWalletApp> createState() => _MyWalletAppState();
}

class _MyWalletAppState extends State<MyWalletApp> {
  final _nav = GlobalKey<NavigatorState>();

  bool _signedIn = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    // When the session ends (log out or expired token), drop every open screen.
    final signedIn = app.user != null;
    if (_signedIn && !signedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        KeypadController.instance.close();
        _nav.currentState?.popUntil((r) => r.isFirst);
      });
    }
    _signedIn = signedIn;

    return MaterialApp(
      title: 'MyWallet',
      debugShowCheckedModeBanner: false,
      navigatorKey: _nav,
      theme: buildTheme(MW.light),
      darkTheme: buildTheme(MW.night),
      themeMode: app.themeMode,
      locale: Locale(app.locale),
      supportedLocales: const [Locale('en'), Locale('fr')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: dark ? MW.night.surface : MW.light.surface,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          ),
          child: OfflineFrame(child: KeypadHost(child: child ?? const SizedBox.shrink())),
        );
      },
      home: const _Gate(),
    );
  }
}

/// Start-up loader, then the sign-in screen or the signed-in app.
class _Gate extends StatelessWidget {
  const _Gate();
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final Widget child;
    if (!app.ready) {
      child = const LogoLoader(key: ValueKey('loader'));
    } else if (app.unreachable) {
      child = const _Offline(key: ValueKey('offline'));
    } else if (app.user == null) {
      child = const LoginScreen(key: ValueKey('login'));
    } else {
      child = const HomeShell(key: ValueKey('shell'));
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 400), child: child);
  }
}

class _Offline extends StatelessWidget {
  const _Offline({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0B4A2F),
      body: Band(
        full: true,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: OopsView(
                onDark: true,
                onRetry: app.retryStart,
                extra: Btn(label: app.t('nav.logout'), kind: BtnKind.glass, onPressed: () => app.signOut(callApi: false)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
