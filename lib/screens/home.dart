import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../ui/blocks.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'history.dart';
import 'money.dart';
import 'notifications.dart';
import 'savings.dart';
import 'shell.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with Loadable<HomeScreen, HomeData> {
  @override
  Future<HomeData> fetch() async {
    final d = HomeData((await Api.instance.get('/home') as Map).cast<String, dynamic>());
    if (mounted && d.json.containsKey('unread_notifications')) AppScope.read(context).setUnread(d.unreadNotifications);
    return d;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final d = data;
    final top = MediaQuery.of(context).padding.top;
    final shell = ShellScope.of(context);

    final actions = [
      (Icons.arrow_upward_rounded, app.t('home.actions.save'), c.gold, c.forest, () => push(context, const DepositScreen())),
      (Icons.send_rounded, app.t('home.actions.send'), c.brandSoft, c.brand, () => shell?.goTab(Tabs.transfer)),
      (Icons.arrow_downward_rounded, app.t('home.actions.withdraw'), c.brandSoft, c.brand, () => push(context, const WithdrawScreen())),
      (Icons.schedule_rounded, app.t('home.actions.history'), c.field, c.ink, () => shell?.goTab(Tabs.history)),
    ];
    Widget band;
    if (d == null) {
      band = Band(
        padding: EdgeInsets.fromLTRB(20, top + 18, 20, 30),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Skel(width: 170, height: 22, onDark: true),
          SizedBox(height: 14),
          Skel(width: 240, height: 13, onDark: true),
          SizedBox(height: 22),
          Skel(width: 210, height: 38, onDark: true),
        ]),
      );
    } else {
      final available = d.savings.where((s) => !s.isLocked && s.isActive).fold<double>(0, (a, s) => a + s.balance);
      final locked = d.savingsTotal - available;
      String show(double n) => app.mask(Fmt.amountOnly(n, app.locale));
      band = Band(
        padding: EdgeInsets.fromLTRB(20, top + 14, 20, 24),
        radius: 30,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
              child: Image.asset('assets/images/logo-mark.png', fit: BoxFit.contain),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.locale == 'fr' ? 'Bonjour,' : 'Hello,', style: const TextStyle(fontSize: 13, color: Color(0xFFCFE6D8))),
                Text(d.user.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(size: 18, color: Colors.white)),
              ]),
            ),
            const NotificationBell(),
            const SizedBox(width: 8),
            GestureDetector(onTap: () => shell?.goTab(Tabs.profile), child: const UserAvatar(size: 40)),
          ]),
          const SizedBox(height: 22),
          Row(children: [
            Expanded(child: Text(app.locale == 'fr' ? 'Solde total MyWallet' : 'Total MyWallet balance', style: const TextStyle(fontSize: 14, color: Color(0xFFCFE6D8)))),
            const BalanceEye(),
          ]),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Row(
              key: ValueKey(app.revealed),
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(show(d.savingsTotal), style: display(size: 38, color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 8),
                Text(d.currency, style: display(size: 16, color: const Color(0xFFB8E94A), weight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text('${app.t('home.locked')} ${show(locked)} · ${app.t('home.available')} ${show(available)} FCFA',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Color(0xFFCFE6D8))),
          const SizedBox(height: 18),
          // Quick actions in a glass card inside the header (v2 mockup).
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: .16)),
            ),
            child: Row(children: [
              for (final (i, a) in actions.indexed)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: a.$5,
                    child: Column(children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: i == 0 ? const Color(0xFFB8E94A) : Colors.white.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(a.$1, size: 20, color: i == 0 ? const Color(0xFF0B4A2F) : Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(a.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      );
    }


    return PageScaffold(
      header: band,
      onRefresh: reload,
      children: [
        if (d == null && error != null)
          LoadError(error: error!, onRetry: reload)
        else ...[
          if (d != null && d.pendingOperations > 0)
            Material(
              color: c.goldSoft,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => shell?.goTab(Tabs.history),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  child: Row(children: [
                    Icon(Icons.hourglass_top_rounded, size: 18, color: c.goldInk),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(app.t('home.pendingOps', {'n': d.pendingOperations}), style: TextStyle(fontWeight: FontWeight.w600, color: c.goldInk))),
                  ]),
                ),
              ),
            ),
          SectionTitle(app.t('home.mySavings'),
              action: (d?.savings.isNotEmpty ?? false) ? app.t('common.seeAll') : null, onAction: () => shell?.goTab(Tabs.savings)),
          if (d == null)
            const SkelCards(n: 2)
          else if (d.savings.isEmpty)
            EmptyState(
              icon: Icons.savings_outlined,
              title: app.t('home.noSavings'),
              text: app.t('home.noSavingsText'),
              action: Btn(label: app.t('home.createSavings'), icon: Icons.add_rounded, onPressed: () => push(context, const SavingsFormScreen())),
            )
          else
            SavingsCarousel(items: d.savings, onOpen: (s) => push(context, SavingsDetailScreen(id: s.id))),
          SectionTitle(app.t('home.recentActivity'), action: app.t('nav.history'), onAction: () => shell?.goTab(Tabs.history)),
          if (d == null)
            const SkelRows(n: 4)
          else if (d.recent.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(app.t('home.noActivity'), style: TextStyle(color: c.muted)))
          else
            MWCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [for (final i in d.recent) HistoryRow(item: i, onTap: () => openHistoryItem(context, i))]),
            ),
        ],
      ],
    );
  }
}
