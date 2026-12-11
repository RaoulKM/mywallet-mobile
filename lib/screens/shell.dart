import 'package:flutter/material.dart';

import '../core/scope.dart';
import '../ui/keypad.dart';
import '../ui/theme.dart';
import 'history.dart';
import 'home.dart';
import 'profile.dart';
import 'savings.dart';
import 'transfer.dart';

/// Lets screens switch tab (Home quick actions -> Transfer / History).
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.goTab, required super.child});
  final void Function(int) goTab;
  static ShellScope? of(BuildContext context) => context.getInheritedWidgetOfExactType<ShellScope>();
  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}

class Tabs {
  static const home = 0, savings = 1, transfer = 2, history = 3, profile = 4;
}

Future<T?> push<T>(BuildContext context, Widget screen) {
  KeypadController.instance.close();
  return Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));
}

/// Signed-in app: 5 tabs with a bottom navigation bar (same as the web app's mobile nav).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;
  final _visited = <int>{0};

  void goTab(int i) {
    KeypadController.instance.close();
    setState(() {
      index = i;
      _visited.add(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final items = [
      (Icons.home_outlined, Icons.home_rounded, app.t('nav.home')),
      (Icons.savings_outlined, Icons.savings_rounded, app.t('nav.savings')),
      (Icons.send_outlined, Icons.send_rounded, app.t('nav.transfer')),
      (Icons.schedule_outlined, Icons.schedule_rounded, app.t('nav.history')),
      (Icons.person_outline_rounded, Icons.person_rounded, app.t('nav.profile')),
    ];
    final pages = [
      const HomeScreen(),
      const SavingsListScreen(),
      const TransferScreen(asTab: true),
      const HistoryScreen(),
      const ProfileScreen(),
    ];
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goTab(0);
      },
      child: ShellScope(
        goTab: goTab,
        child: Scaffold(
          body: IndexedStack(
            index: index,
            children: [for (var i = 0; i < pages.length; i++) _visited.contains(i) ? pages[i] : const SizedBox.shrink()],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.line)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .04), blurRadius: 16, offset: const Offset(0, -4))],
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 64,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: i == Tabs.transfer
                            // Central send button, raised above the bar (v2 mockup).
                            ? Semantics(
                                button: true,
                                label: items[i].$3,
                                child: GestureDetector(
                                  onTap: () => goTab(i),
                                  child: OverflowBox(
                                    maxHeight: 96,
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: Container(
                                        width: 60,
                                        height: 60,
                                        decoration: BoxDecoration(
                                          gradient: MW.headerGradient,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: c.surface, width: 4),
                                          boxShadow: [BoxShadow(color: const Color(0xFF0B4A2F).withValues(alpha: .35), blurRadius: 18, offset: const Offset(0, 8))],
                                        ),
                                        child: Icon(Icons.send_rounded, color: index == i ? const Color(0xFFB8E94A) : Colors.white, size: 24),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => goTab(i),
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 8, top: 6),
                                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(i == index ? items[i].$2 : items[i].$1, size: 23, color: i == index ? c.brand : c.muted),
                                    const SizedBox(height: 3),
                                    Text(
                                      items[i].$3,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11.5, fontWeight: i == index ? FontWeight.w600 : FontWeight.w500, color: i == index ? c.brand : c.muted),
                                    ),
                                  ]),
                                ),
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
