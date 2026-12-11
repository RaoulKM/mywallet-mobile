import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'money.dart';
import 'savings.dart';
import 'shell.dart';
import 'transfer.dart';

/// Bell with the unread badge, for the green headers.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final n = app.unread;
    return Stack(clipBehavior: Clip.none, children: [
      GlassIconButton(
        icon: Icons.notifications_none_rounded,
        tooltip: app.t('notif.title'),
        onPressed: () => push(context, const NotificationsScreen()),
      ),
      if (n > 0)
        Positioned(
          right: -3,
          top: -3,
          child: IgnorePointer(
            child: Container(
              constraints: const BoxConstraints(minWidth: 19),
              height: 19,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFB8E94A),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: const Color(0xFF0B4A2F), width: 2),
              ),
              child: Text(n > 9 ? '9+' : '$n', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF0B4A2F))),
            ),
          ),
        ),
    ]);
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const filters = ['all', 'unread', 'operations', 'savings', 'security'];
  String filter = 'all';
  final items = <AppNotification>[];
  int page = 1;
  int lastPage = 1;
  bool loading = true;
  bool more = false;
  Object? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool next = false}) async {
    final app = AppScope.read(context);
    setState(() {
      if (next) {
        more = true;
      } else {
        loading = true;
        error = null;
      }
    });
    try {
      final p = next ? page + 1 : 1;
      final res = (await Api.instance.get('/notifications?filter=$filter&per_page=20&page=$p') as Map).cast<String, dynamic>();
      final list = ((res['data'] as List?) ?? const []).map((e) => AppNotification((e as Map).cast<String, dynamic>())).toList();
      if (!mounted) return;
      setState(() {
        if (!next) items.clear();
        items.addAll(list);
        page = p;
        lastPage = ((res['meta'] as Map?)?['last_page'] as num?)?.toInt() ?? 1;
      });
      app.setUnread((res['unread_count'] as num?)?.toInt() ?? app.unread);
    } catch (e) {
      if (mounted && !next) setState(() => error = e);
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          more = false;
        });
      }
    }
  }

  Future<void> readAll() async {
    final app = AppScope.read(context);
    try {
      await Api.instance.post('/notifications/read-all');
      app.setUnread(0);
      load();
    } catch (e) {
      if (mounted) toast(context, app.i18n.errorMessage(e));
    }
  }

  Future<void> open(AppNotification n) async {
    final app = AppScope.read(context);
    if (!n.read) {
      Api.instance.post('/notifications/${n.id}/read').then((r) {
        app.setUnread(((r as Map)['unread_count'] as num?)?.toInt() ?? app.unread);
      }).catchError((_) {});
      setState(() => n.json['read'] = true);
    }
    final ref = n.reference;
    final savingsId = (n.json['params'] as Map?)?['savings_id'];
    Widget? screen;
    if (ref != null && ref.contains('-TRF-')) {
      screen = TransferStatusScreen(reference: ref);
    } else if (ref != null && ref.isNotEmpty) {
      screen = OperationScreen(reference: ref);
    } else if (savingsId != null) {
      screen = SavingsDetailScreen(id: '$savingsId');
    }
    if (screen != null) await push(context, screen);
  }

  String group(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return 'older';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (!d.isBefore(today)) return 'today';
    if (d.isAfter(today.subtract(const Duration(days: 7)))) return 'week';
    return 'older';
  }

  String when(String? iso, String locale) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return '';
    final tag = locale == 'fr' ? 'fr_FR' : 'en_GB';
    return group(iso) == 'today' ? DateFormat.Hm(tag).format(d) : DateFormat.E(tag).format(d);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);

    final groups = <String, List<AppNotification>>{};
    for (final n in items) {
      groups.putIfAbsent(group(n.createdAt), () => []).add(n);
    }

    return PageScaffold(
      onRefresh: load,
      header: PageHeader(
        title: app.t('notif.title'),
        subtitle: app.unread > 0 ? app.t('notif.unreadN', {'n': app.unread}) : app.t('notif.allRead'),
        back: true,
        action: app.unread > 0 ? GlassIconButton(icon: Icons.done_all_rounded, tooltip: app.t('notif.readAll'), onPressed: readAll) : null,
        child: SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final f = filters[i];
              final on = f == filter;
              final label = f == 'unread' && app.unread > 0 ? '${app.t('notif.unread')} · ${app.unread}' : app.t('notif.$f');
              return Material(
                color: on ? Colors.white : Colors.white.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(99),
                child: InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () {
                    if (on) return;
                    setState(() => filter = f);
                    load();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: on ? c.forest : Colors.white)),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      children: [
        if (loading && items.isEmpty)
          const MWCard(child: SkelRows(n: 5))
        else if (error != null)
          LoadError(error: error!, onRetry: load)
        else if (items.isEmpty)
          EmptyState(icon: Icons.notifications_none_rounded, title: app.t('notif.emptyTitle'), text: app.t('notif.empty'))
        else ...[
          for (final g in const ['today', 'week', 'older'])
            if (groups[g] != null)
              MWCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(app.t('notif.group.$g'), style: display(size: 16, color: c.ink, weight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  for (var i = 0; i < groups[g]!.length; i++)
                    _Row(n: groups[g]![i], when: when(groups[g]![i].createdAt, app.locale), last: i == groups[g]!.length - 1, onTap: () => open(groups[g]![i])),
                ]),
              ),
          if (page < lastPage) Btn(label: app.t('notif.loadMore'), kind: BtnKind.secondary, loading: more, onPressed: () => load(next: true)),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.n, required this.when, required this.last, required this.onTap});
  final AppNotification n;
  final String when;
  final bool last;
  final VoidCallback onTap;

  static IconData iconOf(String k) => switch (k) {
        'check' => Icons.check_rounded,
        'refresh' => Icons.replay_rounded,
        'upload' => Icons.file_upload_outlined,
        'download' => Icons.file_download_outlined,
        'unlock' => Icons.lock_open_rounded,
        'target' => Icons.track_changes_rounded,
        'shield' => Icons.shield_outlined,
        'fingerprint' => Icons.fingerprint_rounded,
        'key' => Icons.key_outlined,
        'x' => Icons.close_rounded,
        'alert' => Icons.warning_amber_rounded,
        _ => Icons.notifications_none_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final (bg, fg) = switch (n.tone) {
      'success' => (c.brandSoft, c.brand),
      'lime' => (c.goldSoft, c.goldInk),
      'danger' => (c.dangerSoft, c.danger),
      'warning' => (c.goldSoft, c.goldInk),
      _ => (c.infoSoft, c.info),
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(13)),
            child: Icon(iconOf(n.icon), size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(n.title, style: TextStyle(fontSize: 14.5, fontWeight: n.read ? FontWeight.w500 : FontWeight.w600, color: c.ink))),
                const SizedBox(width: 8),
                Text(when, style: TextStyle(fontSize: 11.5, color: c.muted)),
                if (!n.read) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Container(width: 8, height: 8, decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle)),
                  ),
                ],
              ]),
              const SizedBox(height: 3),
              Text(n.body, style: TextStyle(fontSize: 13, color: c.muted, height: 1.35)),
            ]),
          ),
        ]),
      ),
    );
  }
}
