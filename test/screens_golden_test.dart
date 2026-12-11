// Renders key screens with fake API data into PNGs (manual visual check).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mywallet/core/api.dart';
import 'package:mywallet/core/app_state.dart';
import 'package:mywallet/core/i18n.dart';
import 'package:mywallet/core/models.dart';
import 'package:mywallet/core/scope.dart';
import 'package:mywallet/screens/auth.dart';
import 'package:mywallet/screens/shell.dart';
import 'package:mywallet/screens/transfer.dart';
import 'package:mywallet/screens/money.dart';
import 'package:mywallet/ui/broken_piggy.dart';
import 'package:mywallet/ui/keypad.dart';
import 'package:mywallet/ui/offline.dart';
import 'package:mywallet/ui/widgets.dart';
import 'package:mywallet/ui/theme.dart';

final user = {
  'id': 1,
  'first_name': 'Raoul',
  'last_name': 'Kom',
  'full_name': 'Raoul Kom',
  'phone': '237677123456',
  'created_at': '2026-03-01T10:00:00Z',
  'birth_date': '1995-05-02'
};
final pots = [
  {
    'id': 'a',
    'name': 'Projet maison',
    'type': 'bloquee',
    'balance': 450000,
    'currency': 'XAF',
    'goal_amount': 1000000,
    'progress_percent': 45,
    'unlock_date': '2027-06-15',
    'is_locked': true,
    'can_withdraw': false,
    'auto_deposit': {'enabled': true, 'amount': 25000, 'day': 5, 'next_on': '2027-01-05'},
    'status': 'active'
  },
  {
    'id': 'b',
    'name': 'Épargne libre',
    'type': 'libre',
    'balance': 82500,
    'currency': 'XAF',
    'goal_amount': null,
    'progress_percent': null,
    'unlock_date': null,
    'is_locked': false,
    'can_withdraw': true,
    'auto_deposit': {'enabled': false},
    'status': 'active'
  },
];
final recent = [
  {
    'reference': 'TR1',
    'type': 'transfer_out',
    'label': 'Envoyé à Jean Mbarga',
    'amount': 15000,
    'currency': 'XAF',
    'status': 'successful',
    'created_at': '2026-12-10T09:12:00Z'
  },
  {
    'reference': 'DP1',
    'type': 'deposit',
    'label': 'Dépôt · Projet maison',
    'amount': 25000,
    'currency': 'XAF',
    'status': 'pending',
    'created_at': '2026-12-09T18:40:00Z'
  },
  {
    'reference': 'IN1',
    'type': 'transfer_in',
    'label': 'Reçu de Awa N.',
    'amount': 5000,
    'currency': 'XAF',
    'status': 'successful',
    'created_at': '2026-12-08T12:05:00Z'
  },
];

http.Client fake() => MockClient((req) async {
      final p = req.url.path.replaceFirst('/api/v1', '');
      Object body = {};
      if (p == '/home') body = {'user': user, 'savings_total': 532500, 'currency': 'XAF', 'savings': pots, 'pending_operations': 1, 'recent': recent};
      if (p == '/savings') body = {'data': pots};
      if (p == '/history')
        body = {
          'data': recent,
          'meta': {'total': 3}
        };
      if (p == '/me/sessions')
        body = [
          {'id': 1, 'name': 'mobile', 'last_used_at': '2026-12-10T09:00:00Z', 'current': true}
        ];
      if (p == '/transfers/recipients/recent')
        body = {
          'data': [
            {'phone': '237699001122', 'name': 'Jean Mbarga'},
            {'phone': '237655443322', 'name': 'Awa N.'}
          ]
        };
      if (p == '/transfers/recipient') body = {'phone': '237699001122', 'momo_status': 'found', 'name': 'JEAN MBARGA', 'is_mywallet_user': true};
      if (p.startsWith('/transfers/TR')) {
        body = {
          'data': {
            'reference': 'TR1',
            'recipient_phone': '237699001122',
            'recipient_name': 'Jean Mbarga',
            'sender_phone': '237677123456',
            'amount': 15000,
            'fee': 150,
            'total': 15150,
            'currency': 'XAF',
            'status': 'disbursing',
            'disbursement_attempts': 1,
            'created_at': '2026-12-10T09:12:00Z'
          }
        };
      }
      if (p.startsWith('/savings-transactions/')) {
        body = {
          'data': {
            'reference': 'DP9',
            'type': 'deposit',
            'amount': 25000,
            'fee': 0,
            'currency': 'XAF',
            'msisdn': '237677123456',
            'status': 'pending',
            'created_at': '2026-12-11T09:12:00Z'
          }
        };
      }
      return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
    });

Future<void> loadFonts() async {
  for (final fam in ['Inter', 'Manrope']) {
    final l = FontLoader(fam);
    for (final w in [4, 5, 6, 7, 8]) {
      l.addFont(rootBundle.load('assets/fonts/$fam-${w}00.ttf'));
    }
    await l.load();
  }
  final icons = FontLoader('MaterialIcons');
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter';
  icons.addFont(Future.value(ByteData.sublistView(File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
  await icons.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.preload();
    await loadFonts();
    Api.instance.client = fake();
  });

  Future<void> shot(WidgetTester tester, String name, Widget home,
      {bool dark = false, String locale = 'fr', Future<void> Function()? act, bool signedIn = true, bool offline = false, bool returning = false}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    final s = AppState()
      ..ready = true
      ..locale = locale;
    if (signedIn) s.user = User(user);
    if (returning) {
      s.lastPhone = '237677123456';
      s.lastName = 'Raoul';
    }
    s.offline = offline;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: AppScope(
        state: s,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(dark ? MW.night : MW.light),
          builder: (c, w) => OfflineFrame(child: KeypadHost(child: w!)),
          home: home,
        ),
      ),
    ));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    if (act != null) await act();
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        final img = e.widget as Image;
        await precacheImage(img.image, e);
      }
    });
    await tester.pump(const Duration(milliseconds: 500));
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ImageByteFormat.png);
      File('/home/user/shots/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('home light', (t) => shot(t, '1-accueil', const HomeShell()));
  testWidgets('home dark', (t) => shot(t, '2-accueil-sombre', const HomeShell(), dark: true));
  testWidgets(
      'login',
      (t) => shot(t, '0-connexion', const LoginScreen(), signedIn: false, act: () async {
            await t.tap(find.text('6 77 12 34 56'));
            await t.pump();
            await t.pump(const Duration(milliseconds: 500));
          }));
  testWidgets('login returning', (t) => shot(t, '0b-connexion-retour', const LoginScreen(), signedIn: false, returning: true));
  testWidgets(
      'transfer',
      (t) => shot(t, '3-transfert', const TransferScreen(), act: () async {
            await t.tap(find.text('Jean M.').first);
            await t.runAsync(() => Future.delayed(const Duration(milliseconds: 600)));
            await t.pump(const Duration(milliseconds: 400));
            await t.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
            await t.pump(const Duration(milliseconds: 400));
          }));
  testWidgets('oops light',
      (t) => shot(t, '7-oups', Scaffold(body: SafeArea(child: Center(child: Padding(padding: const EdgeInsets.all(24), child: OopsView(onRetry: () {})))))));
  testWidgets(
      'oops dark band',
      (t) => shot(
          t,
          '8-oups-demarrage',
          Scaffold(
              backgroundColor: const Color(0xFF062F1E),
              body: Band(
                  full: true,
                  child: SafeArea(child: Center(child: Padding(padding: const EdgeInsets.all(28), child: OopsView(onDark: true, onRetry: () {}))))))));
  testWidgets('home offline', (t) => shot(t, '9-hors-ligne', const HomeShell(), offline: true));
  testWidgets('deposit offline', (t) => shot(t, '10-depot-hors-ligne', const DepositScreen(), offline: true));
  testWidgets('deposit pending', (t) => shot(t, '6-depot-en-attente', const OperationScreen(reference: 'DP9')));
  testWidgets('transfer status', (t) => shot(t, '4-suivi-transfert', const TransferStatusScreen(reference: 'TR1')));
  testWidgets(
      'savings tab',
      (t) => shot(t, '5-epargne', const HomeShell(), act: () async {
            await t.tap(find.text('Épargne').last);
            await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
            await t.pump(const Duration(milliseconds: 600));
          }));
}
