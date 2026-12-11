import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mywallet/core/app_state.dart';
import 'package:mywallet/core/i18n.dart';
import 'package:mywallet/core/scope.dart';
import 'package:mywallet/screens/auth.dart';
import 'package:mywallet/screens/shell.dart';
import 'package:mywallet/screens/savings.dart';
import 'package:mywallet/screens/money.dart';
import 'package:mywallet/core/models.dart';
import 'package:mywallet/ui/keypad.dart';
import 'package:mywallet/ui/theme.dart';
import 'package:mywallet/ui/blocks.dart';

Widget host(AppState s, Widget child, {bool dark = false}) => AppScope(
      state: s,
      child: MaterialApp(
        theme: buildTheme(dark ? MW.night : MW.light),
        builder: (c, w) => KeypadHost(child: w!),
        home: child,
      ),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.preload();
  });

  testWidgets('login renders and keypad types the phone', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    final s = AppState();
    await tester.pumpWidget(host(s, const LoginScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.text('6 77 12 34 56'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    for (final k in ['6', '7', '7']) {
      await tester.tap(find.text(k).first);
      await tester.pump();
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('6 77'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signup + forgot render in FR dark', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    final s = AppState()..locale = 'fr';
    await tester.pumpWidget(host(s, const SignupScreen(), dark: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Créez votre compte'), findsWidgets);
    await tester.pumpWidget(host(s, const ForgotPinScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('pin sheet has 4 boxes and auto-submits', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    final s = AppState();
    String? got;
    await tester.pumpWidget(host(
        s,
        Builder(
          builder: (ctx) => Scaffold(
            body: Center(child: TextButton(onPressed: () => confirmPin(ctx, onConfirm: (p) async => got = p['pin']), child: const Text('open'))),
          ),
        )));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(DigitBoxes), findsOneWidget);
    for (final k in ['1', '2', '3', '4']) {
      await tester.tap(find.text(k).first);
      await tester.pump();
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(got, '1234');
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed-in tabs and forms render (API offline)', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    final s = AppState()
      ..ready = true
      ..user = User({'id': 1, 'first_name': 'Raoul', 'last_name': 'K', 'full_name': 'Raoul K', 'phone': '237677123456', 'created_at': '2026-12-01T10:00:00Z'});
    for (final dark in [false, true]) {
      await tester.pumpWidget(host(s, const HomeShell(), dark: dark));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      for (final tab in ['Savings', 'Transfer', 'History', 'Profile', 'Home']) {
        await tester.tap(tab == 'Transfer' ? find.byIcon(Icons.send_rounded).last : find.text(tab).last);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final e = tester.takeException();
        if (e is FlutterError) debugPrint(e.toStringDeep());
        expect(e, isNull, reason: tab);
      }
    }
    for (final w in [const SavingsFormScreen(), const DepositScreen(), const WithdrawScreen(), const OperationScreen(reference: 'X')]) {
      await tester.pumpWidget(host(s, w));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }
  });
}
