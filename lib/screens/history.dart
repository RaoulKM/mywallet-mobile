import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../ui/blocks.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'money.dart';
import 'shell.dart';
import 'transfer.dart';

void openHistoryItem(BuildContext context, HistoryItem i) {
  push(context, i.isTransfer ? TransferStatusScreen(reference: i.reference) : OperationScreen(reference: i.reference));
}

const _statuses = ['pending', 'successful', 'failed', 'expired', 'disbursing', 'refund_pending', 'refunded', 'refund_failed'];

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const perPage = 20;
  String type = 'all';
  String status = '';
  String from = '';
  String to = '';
  List<HistoryItem> items = [];
  int total = 0;
  int page = 1;
  bool loading = true;
  Object? error;
  int _version = -1;
  String _locale = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    if (app.dataVersion != _version || app.locale != _locale) {
      _version = app.dataVersion;
      _locale = app.locale;
      load(1);
    }
  }

  Future<void> load(int p) async {
    setState(() => loading = true);
    try {
      final res = await Api.instance.get('/history${Api.qs({
            'type': type == 'all' ? null : type,
            'status': status,
            'from': from,
            'to': to,
            'page': p,
            'per_page': perPage,
          })}');
      final list = listOf(res).map(HistoryItem.new).toList();
      if (!mounted) return;
      setState(() {
        items = p == 1 ? list : [...items, ...list];
        total = ((res as Map)['meta'] as Map?)?['total'] as int? ?? items.length;
        page = p;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void setType(String v) {
    setState(() => type = v);
    load(1);
  }

  Future<void> openFilters() async {
    final app = AppScope.read(context);
    await showSheet<void>(
      context,
      title: app.t('history.filtersTitle'),
      builder: (ctx) => _FiltersBody(
        status: status,
        from: from,
        to: to,
        onApply: (s, f, t) {
          Navigator.of(ctx).pop();
          setState(() {
            status = s;
            from = f;
            to = t;
          });
          load(1);
        },
      ),
    );
  }

  Future<void> openExport() async {
    final app = AppScope.read(context);
    await showSheet<void>(context, title: app.t('history.exportTitle'), builder: (_) => const _ExportBody());
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final activeCount = (status.isNotEmpty ? 1 : 0) + (from.isNotEmpty || to.isNotEmpty ? 1 : 0);
    final types = [
      ('all', app.t('history.all')),
      ('deposit', app.t('history.types.deposit')),
      ('withdrawal', app.t('history.types.withdrawal')),
      ('transfer_out', app.t('history.types.transfer_out')),
      ('transfer_in', app.t('history.types.transfer_in')),
    ];

    return PageScaffold(
      onRefresh: () => load(1),
      header: PageHeader(
        title: app.t('history.title'),
        subtitle: app.t('history.subtitle'),
        action: GlassIconButton(icon: Icons.description_outlined, tooltip: app.t('history.export'), onPressed: openExport),
      ),
      children: [
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: types.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => Chip2(label: types[i].$2, selected: type == types[i].$1, onTap: () => setType(types[i].$1)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: activeCount > 0 ? c.brandSoft : c.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: BorderSide(color: activeCount > 0 ? c.brand : c.line)),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: openFilters,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  Icon(Icons.tune_rounded, size: 18, color: activeCount > 0 ? c.brand : c.ink),
                  if (activeCount > 0) ...[
                    const SizedBox(width: 6),
                    CircleAvatar(
                        radius: 10,
                        backgroundColor: c.brand,
                        child: Text('$activeCount', style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600))),
                  ],
                ]),
              ),
            ),
          ),
        ]),
        if (activeCount > 0)
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (status.isNotEmpty)
              _RemovableChip(
                label: app.t('status.$status'),
                onRemove: () {
                  setState(() => status = '');
                  load(1);
                },
              ),
            if (from.isNotEmpty || to.isNotEmpty)
              _RemovableChip(
                label: '${from.isEmpty ? '…' : Fmt.date(from, app.locale)} → ${to.isEmpty ? '…' : Fmt.date(to, app.locale)}',
                onRemove: () {
                  setState(() {
                    from = '';
                    to = '';
                  });
                  load(1);
                },
              ),
          ]),
        if (error != null && items.isEmpty)
          LoadError(error: error!, onRetry: () => load(1))
        else if (loading && items.isEmpty)
          const SkelRows()
        else if (items.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: c.line)),
            child: Text(app.t('history.empty'), textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
          )
        else ...[
          Column(children: [for (final i in items) HistoryRow(item: i, onTap: () => openHistoryItem(context, i))]),
          if (items.length < total)
            Center(child: Btn(label: app.t('history.loadMore'), kind: BtnKind.secondary, expand: false, loading: loading, onPressed: () => load(page + 1))),
        ],
      ],
    );
  }
}

class _RemovableChip extends StatelessWidget {
  const _RemovableChip({required this.label, required this.onRemove});
  final String label;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Container(
      height: 32,
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.brand)),
        IconButton(
          visualDensity: VisualDensity.compact,
          iconSize: 15,
          onPressed: onRemove,
          tooltip: AppScope.of(context).t('common.close'),
          icon: Icon(Icons.close_rounded, color: c.brand),
        ),
      ]),
    );
  }
}

class _FiltersBody extends StatefulWidget {
  const _FiltersBody({required this.status, required this.from, required this.to, required this.onApply});
  final String status, from, to;
  final void Function(String status, String from, String to) onApply;
  @override
  State<_FiltersBody> createState() => _FiltersBodyState();
}

class _FiltersBodyState extends State<_FiltersBody> {
  late String status = widget.status, from = widget.from, to = widget.to;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(app.t('common.status'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final s in ['', ..._statuses])
          Chip2(label: s.isEmpty ? app.t('history.allStatuses') : app.t('status.$s'), selected: status == s, onTap: () => setState(() => status = s)),
      ]),
      const SizedBox(height: 18),
      Text(app.t('history.period'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: DateField(
            compact: true,
            label: app.t('history.from'),
            value: from,
            last: DateTime.tryParse(to) ?? DateTime.now(),
            onChanged: (v) => setState(() => from = v),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DateField(
            compact: true,
            label: app.t('history.to'),
            value: to,
            first: DateTime.tryParse(from) ?? DateTime(2020),
            last: DateTime.now(),
            onChanged: (v) => setState(() => to = v),
          ),
        ),
      ]),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(
          flex: 2,
          child: Btn(
            label: app.t('history.resetFilters'),
            kind: BtnKind.secondary,
            onPressed: () => setState(() {
              status = '';
              from = '';
              to = '';
            }),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(flex: 3, child: Btn(label: app.t('history.showResults'), onPressed: () => widget.onApply(status, from, to))),
      ]),
    ]);
  }
}

class _ExportBody extends StatefulWidget {
  const _ExportBody();
  @override
  State<_ExportBody> createState() => _ExportBodyState();
}

class _ExportBodyState extends State<_ExportBody> {
  String from = Fmt.todayIso(-30);
  String to = Fmt.todayIso();
  String busy = '';
  String error = '';

  Future<void> export(String format) async {
    final app = AppScope.read(context);
    setState(() {
      busy = format;
      error = '';
    });
    try {
      await downloadAndOpen(context, '/statements${Api.qs({'from': from, 'to': to, 'format': format})}', 'statement-$from-$to.$format');
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => error = app.i18n.errorMessage(e));
    } finally {
      if (mounted) setState(() => busy = '');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(app.t('history.exportText'), style: TextStyle(fontSize: 14, color: c.muted)),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
            child:
                DateField(compact: true, label: app.t('history.from'), value: from, last: DateTime.tryParse(to), onChanged: (v) => setState(() => from = v))),
        const SizedBox(width: 10),
        Expanded(
            child: DateField(
                compact: true,
                label: app.t('history.to'),
                value: to,
                first: DateTime.tryParse(from),
                last: DateTime.now(),
                onChanged: (v) => setState(() => to = v))),
      ]),
      if (error.isNotEmpty) ...[const SizedBox(height: 12), AlertBox(error)],
      const SizedBox(height: 18),
      Row(children: [
        Expanded(
            child: Btn(
                label: app.t('history.pdf'),
                icon: Icons.picture_as_pdf_outlined,
                loading: busy == 'pdf',
                onPressed: busy.isEmpty ? () => export('pdf') : null)),
        const SizedBox(width: 10),
        Expanded(
            child: Btn(
                label: app.t('history.csv'),
                kind: BtnKind.secondary,
                icon: Icons.table_chart_outlined,
                loading: busy == 'csv',
                onPressed: busy.isEmpty ? () => export('csv') : null)),
      ]),
    ]);
  }
}
