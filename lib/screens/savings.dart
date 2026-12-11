import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../ui/blocks.dart';
import '../ui/keypad.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'money.dart';
import 'shell.dart';

// ---------------------------------------------------------------- List

class SavingsListScreen extends StatefulWidget {
  const SavingsListScreen({super.key});
  @override
  State<SavingsListScreen> createState() => _SavingsListScreenState();
}

class _SavingsListScreenState extends State<SavingsListScreen> with Loadable<SavingsListScreen, List<SavingsAccount>> {
  @override
  Future<List<SavingsAccount>> fetch() async => listOf(await Api.instance.get('/savings')).map(SavingsAccount.new).toList();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final list = data ?? const [];
    final active = list.where((s) => s.isActive).toList();
    final closed = list.where((s) => !s.isActive).toList();
    final total = active.fold<double>(0, (a, s) => a + s.balance);

    return PageScaffold(
      onRefresh: reload,
      header: PageHeader(
        title: app.t('savings.title'),
        subtitle: app.t('savings.subtitle'),
        action: Material(
          color: const Color(0xFFB8E94A),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => push(context, const SavingsFormScreen()),
            child: Tooltip(
              message: app.t('savings.new'),
              child: const SizedBox(width: 42, height: 42, child: Icon(Icons.add_rounded, color: Color(0xFF0B4A2F))),
            ),
          ),
        ),
        child: active.isEmpty
            ? null
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(app.t('home.totalSaved'), style: const TextStyle(fontSize: 14, color: Color(0xFFCFE6D8))),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(app.mask(Fmt.money(total, app.locale)), style: display(size: 24, color: Colors.white)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${active.length} ${app.locale == 'fr' ? 'épargne(s)' : 'pot(s)'} · ${active.where((s) => s.isBloquee).length} ${app.t('savings.bloquee').toLowerCase()} · ${active.where((s) => !s.isBloquee).length} ${app.t('savings.libre').toLowerCase()}',
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFFCFE6D8)),
                      ),
                    ]),
                  ),
                  const BalanceEye(),
                ]),
              ),
      ),
      children: [
        if (data == null && loading)
          const SkelCards()
        else if (data == null && error != null)
          LoadError(error: error!, onRetry: reload)
        else if (list.isEmpty)
          EmptyState(
            icon: Icons.savings_outlined,
            title: app.t('home.noSavings'),
            text: app.t('home.noSavingsText'),
            action: Btn(label: app.t('home.createSavings'), icon: Icons.add_rounded, onPressed: () => push(context, const SavingsFormScreen())),
          )
        else ...[
          for (final s in active) SavingsRow(s: s, onTap: () => push(context, SavingsDetailScreen(id: s.id))),
          _CreateDashed(label: app.t('home.createSavings'), onTap: () => push(context, const SavingsFormScreen())),
          if (closed.isNotEmpty) ...[
            Text(app.t('savings.closed'), style: display(size: 16, color: c.muted)),
            for (final s in closed) Opacity(opacity: .7, child: SavingsRow(s: s, onTap: () => push(context, SavingsDetailScreen(id: s.id)))),
          ],
        ],
      ],
    );
  }
}

class _CreateDashed extends StatelessWidget {
  const _CreateDashed({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: CustomPaint(
        painter: _DashPainter(c.muted.withValues(alpha: .45)),
        child: SizedBox(
          height: 54,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.add_rounded, size: 20, color: c.brand),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: c.brand)),
          ]),
        ),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

// ---------------------------------------------------------------- Detail

class SavingsDetailScreen extends StatefulWidget {
  const SavingsDetailScreen({super.key, required this.id});
  final String id;
  @override
  State<SavingsDetailScreen> createState() => _SavingsDetailScreenState();
}

class _SavingsDetailScreenState extends State<SavingsDetailScreen> with Loadable<SavingsDetailScreen, SavingsAccount> {
  @override
  Future<SavingsAccount> fetch() async => SavingsAccount(dataOf(await Api.instance.get('/savings/${widget.id}')));

  Future<void> closePot(SavingsAccount s) async {
    final app = AppScope.read(context);
    await showSheet<void>(
      context,
      title: app.t('savings.closePot'),
      builder: (ctx) => _CloseBody(
        s: s,
        onDone: () {
          Navigator.of(ctx).pop();
          app.bump();
          Navigator.of(context).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final s = data;
    if (s == null) {
      return PageScaffold(
        header: PageHeader(title: app.t('savings.title'), back: true),
        children: [if (error != null) LoadError(error: error!, onRetry: reload) else const SkelDetail()],
      );
    }
    final bloquee = s.isBloquee;
    return PageScaffold(
      onRefresh: reload,
      header: PageHeader(
        title: s.name,
        back: true,
        action: s.isActive
            ? GlassIconButton(
                icon: Icons.edit_outlined,
                tooltip: app.t('savings.edit'),
                onPressed: () => push(context, SavingsFormScreen(initial: s)),
              )
            : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(bloquee && s.isLocked ? Icons.lock_outline_rounded : Icons.lock_open_rounded, size: 16, color: const Color(0xFFB8E94A)),
            const SizedBox(width: 6),
            Text(bloquee ? app.t('savings.bloquee') : app.t('savings.libre'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFB8E94A))),
            if (!s.isActive) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(99)),
                child: Text(app.t('savings.closed'), style: const TextStyle(fontSize: 12, color: Color(0xFFCFE6D8))),
              ),
            ],
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text(app.t('savings.balance'), style: const TextStyle(fontSize: 14, color: Color(0xFFCFE6D8)))),
            const BalanceEye(),
          ]),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(app.mask(Fmt.money(s.balance, app.locale, s.currency)), style: display(size: 36, color: Colors.white))),
          if (bloquee && s.unlockDate != null) ...[
            const SizedBox(height: 6),
            Text(s.isLocked ? app.t('savings.unlockOn', {'date': Fmt.date(s.unlockDate, app.locale)}) : app.t('savings.unlocked'),
                style: const TextStyle(fontSize: 14, color: Color(0xFFCFE6D8))),
          ],
          if (s.goalAmount != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (s.progressPercent / 100).clamp(0, 1),
                minHeight: 8,
                backgroundColor: Colors.white.withValues(alpha: .12),
                color: const Color(0xFFB8E94A),
              ),
            ),
            const SizedBox(height: 6),
            Text(app.t('savings.goalOf', {'p': s.progressPercent.round(), 'goal': Fmt.money(s.goalAmount!, app.locale, s.currency)}),
                style: const TextStyle(fontSize: 13, color: Color(0xFFCFE6D8))),
          ],
          if (s.isActive) ...[
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: Btn(
                    label: app.t('savings.deposit'),
                    kind: BtnKind.gold,
                    icon: Icons.arrow_upward_rounded,
                    onPressed: () => push(context, DepositScreen(potId: s.id))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Btn(
                  label: app.t('savings.withdraw'),
                  kind: BtnKind.glass,
                  icon: s.canWithdraw ? Icons.arrow_downward_rounded : Icons.lock_outline_rounded,
                  onPressed: s.canWithdraw ? () => push(context, WithdrawScreen(potId: s.id)) : null,
                ),
              ),
            ]),
          ],
        ]),
      ),
      children: [
        MWCard(
          padding: const EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.repeat_rounded, color: c.brand, size: 20)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.t('savings.autoDeposit'), style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                if (s.autoEnabled && s.autoAmount != null) ...[
                  Text(app.t('savings.autoDepositOn', {'amount': Fmt.money(s.autoAmount!, app.locale, s.currency), 'day': s.autoDay ?? ''}),
                      style: TextStyle(fontSize: 13.5, color: c.muted)),
                  if (s.autoNextOn != null)
                    Text(app.t('savings.autoDepositNext', {'date': Fmt.date(s.autoNextOn, app.locale)}), style: TextStyle(fontSize: 13, color: c.muted)),
                ] else
                  Text(app.t('savings.autoDepositOff'), style: TextStyle(fontSize: 13.5, color: c.muted)),
              ]),
            ),
          ]),
        ),
        SectionTitle(app.t('savings.transactions')),
        if (s.transactions.isEmpty)
          Text(app.t('savings.noTransactions'), style: TextStyle(color: c.muted))
        else
          Column(children: [
            for (final tx in s.transactions)
              TxRow(
                icon: tx.isDeposit ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                bg: tx.isDeposit ? c.brandSoft : c.field,
                fg: tx.isDeposit ? c.brand : c.ink,
                title: '${app.t('savings.txType.${tx.type}')}${tx.isAuto ? ' · ${app.t('savings.auto')}' : ''}',
                subtitle: Fmt.dateTime(tx.createdAt, app.locale),
                amount: '${tx.isDeposit ? '+' : '−'}${Fmt.money(tx.amount, app.locale, tx.currency)}',
                positive: tx.isDeposit,
                status: tx.status,
                onTap: () => push(context, OperationScreen(reference: tx.reference)),
              ),
          ]),
        if (s.isActive)
          Align(
            alignment: Alignment.centerLeft,
            child: LinkText(app.t('savings.closePot'), color: c.danger, onTap: () => closePot(s)),
          ),
      ],
    );
  }
}

class _CloseBody extends StatefulWidget {
  const _CloseBody({required this.s, required this.onDone});
  final SavingsAccount s;
  final VoidCallback onDone;
  @override
  State<_CloseBody> createState() => _CloseBodyState();
}

class _CloseBodyState extends State<_CloseBody> {
  bool busy = false;
  String error = '';
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = widget.s;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(app.t('savings.closeConfirm', {'name': s.name}), style: const TextStyle(fontSize: 15)),
      if (s.balance > 0) ...[const SizedBox(height: 12), AlertBox(app.t('savings.closeNotEmpty'), kind: AlertKind.warning)],
      if (error.isNotEmpty) ...[const SizedBox(height: 12), AlertBox(error)],
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: Btn(label: app.t('common.cancel'), kind: BtnKind.secondary, onPressed: () => Navigator.of(context).pop())),
        const SizedBox(width: 10),
        Expanded(
          child: Btn(
            needsNetwork: true,
            label: app.t('common.confirm'),
            kind: BtnKind.danger,
            loading: busy,
            onPressed: s.balance > 0
                ? null
                : () async {
                    setState(() {
                      busy = true;
                      error = '';
                    });
                    try {
                      await Api.instance.delete('/savings/${s.id}');
                      widget.onDone();
                    } catch (e) {
                      setState(() {
                        error = app.i18n.errorMessage(e);
                        busy = false;
                      });
                    }
                  },
          ),
        ),
      ]),
    ]);
  }
}

// ---------------------------------------------------------------- Create / edit

class SavingsFormScreen extends StatefulWidget {
  const SavingsFormScreen({super.key, this.initial});
  final SavingsAccount? initial;
  @override
  State<SavingsFormScreen> createState() => _SavingsFormScreenState();
}

class _SavingsFormScreenState extends State<SavingsFormScreen> {
  late final SavingsAccount? init = widget.initial;
  bool get editing => init != null;
  late final name = TextEditingController(text: init?.name ?? '');
  late String type = init?.type ?? 'libre';
  late String unlockDate = init?.unlockDate ?? '';
  late String goal = init?.goalAmount?.round().toString() ?? '';
  late bool autoEnabled = init?.autoEnabled ?? false;
  late String autoAmount = init?.autoAmount?.round().toString() ?? '';
  late String autoDay = init?.autoDay?.toString() ?? '';
  String initialDeposit = '';
  Map<String, List<String>> fields = {};
  String error = '';
  bool loading = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  String? fe(String k) => fields[k]?.isNotEmpty == true ? fields[k]!.first : null;

  Map<String, Object?> payload() {
    num? n(String s) => s.isEmpty ? null : int.parse(s);
    final body = <String, Object?>{
      'name': name.text.trim(),
      'goal_amount': n(goal),
      'auto_deposit_enabled': autoEnabled,
      'auto_deposit_amount': autoEnabled ? n(autoAmount) : null,
      'auto_deposit_day': autoEnabled ? n(autoDay) : null,
    };
    if (!editing) {
      body['type'] = type;
      body['unlock_date'] = type == 'bloquee' ? unlockDate : null;
      if (initialDeposit.isNotEmpty) body['initial_deposit'] = int.parse(initialDeposit);
    } else if (type == 'bloquee' && unlockDate.isNotEmpty) {
      body['unlock_date'] = unlockDate;
    }
    return body;
  }

  Future<void> submit() async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      loading = true;
      error = '';
    });
    try {
      if (editing) {
        await Api.instance.patch('/savings/${init!.id}', payload());
        app.bump();
        if (mounted) Navigator.of(context).pop();
      } else {
        final res = await Api.instance.post('/savings', payload());
        app.bump();
        if (!mounted) return;
        // A first deposit starts a MoMo request: follow it on the operation screen.
        final m = (res as Map);
        final dep = m['deposit'];
        final created = SavingsAccount(dataOf(m['savings'] ?? m));
        if (dep is Map && dep['reference'] != null) {
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => OperationScreen(reference: '${dep['reference']}')));
        } else {
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SavingsDetailScreen(id: created.id)));
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ApiError) fields = e.fields;
        error = app.i18n.errorMessage(e);
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final minUnlock = editing && init!.unlockDate != null ? (DateTime.tryParse(init!.unlockDate!) ?? tomorrow) : tomorrow;
    return PageScaffold(
      header: PageHeader(title: editing ? app.t('savings.form.editTitle') : app.t('savings.form.createTitle'), back: true),
      children: [
        MWCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            MWTextField(
                label: app.t('savings.form.name'),
                hint: app.t('savings.form.namePlaceholder'),
                controller: name,
                maxLength: 80,
                error: fe('name'),
                textCapitalization: TextCapitalization.sentences),
            if (!editing) ...[
              const SizedBox(height: 18),
              Text(app.t('savings.form.type'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
              const SizedBox(height: 8),
              for (final (v, title, desc, icon) in [
                ('libre', app.t('savings.libre'), app.t('savings.form.libreDesc'), Icons.lock_open_rounded),
                ('bloquee', app.t('savings.bloquee'), app.t('savings.form.bloqueeDesc'), Icons.lock_outline_rounded),
              ]) ...[
                _TypeOption(selected: type == v, title: title, desc: desc, icon: icon, gold: v == 'bloquee', onTap: () => setState(() => type = v)),
                const SizedBox(height: 10),
              ],
            ],
            if (type == 'bloquee') ...[
              const SizedBox(height: 8),
              DateField(
                label: app.t('savings.form.unlockDate'),
                value: unlockDate,
                first: minUnlock,
                last: DateTime.now().add(const Duration(days: 365 * 30)),
                hint: app.t('savings.form.unlockDateHint'),
                error: fe('unlock_date'),
                onChanged: (v) => setState(() => unlockDate = v),
              ),
            ],
            const SizedBox(height: 18),
            NumField(
              label: '${app.t('savings.form.goalAmount')} (${app.t('common.optional')})',
              kind: NumKind.amount,
              value: goal,
              error: fe('goal_amount'),
              onChanged: (v) => setState(() => goal = v),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: c.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(app.t('savings.form.autoDeposit'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(app.t('savings.form.autoDepositDesc'), style: TextStyle(fontSize: 13, color: c.muted)),
                    ]),
                  ),
                  Switch(value: autoEnabled, activeTrackColor: c.brand, onChanged: (v) => setState(() => autoEnabled = v)),
                ]),
                if (autoEnabled) ...[
                  const SizedBox(height: 14),
                  NumField(
                      label: app.t('savings.form.autoAmount'),
                      kind: NumKind.amount,
                      value: autoAmount,
                      error: fe('auto_deposit_amount'),
                      onChanged: (v) => setState(() => autoAmount = v)),
                  const SizedBox(height: 14),
                  NumField(
                    label: app.t('savings.form.autoDay'),
                    maxLength: 2,
                    value: autoDay,
                    error: fe('auto_deposit_day'),
                    onChanged: (v) => setState(() => autoDay = (int.tryParse(v) ?? 0) > 28 ? '28' : v),
                  ),
                ],
              ]),
            ),
            if (!editing) ...[
              const SizedBox(height: 18),
              NumField(
                label: '${app.t('savings.form.initialDeposit')} (${app.t('common.optional')})',
                kind: NumKind.amount,
                value: initialDeposit,
                hint: app.t('savings.form.initialDepositHint'),
                error: fe('initial_deposit'),
                onChanged: (v) => setState(() => initialDeposit = v),
              ),
            ],
            if (error.isNotEmpty) ...[const SizedBox(height: 16), AlertBox(error)],
            const SizedBox(height: 18),
            Btn(
              needsNetwork: true,
              label: editing ? app.t('common.save') : app.t('savings.form.create'),
              loading: loading,
              onPressed: name.text.trim().isEmpty && !editing ? null : submit,
            ),
          ]),
        ),
      ],
    );
  }
}

class _TypeOption extends StatelessWidget {
  const _TypeOption({required this.selected, required this.title, required this.desc, required this.icon, required this.gold, required this.onTap});
  final bool selected, gold;
  final String title, desc;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Material(
      color: selected ? c.brandSoft.withValues(alpha: .6) : Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: selected ? c.brand : c.line, width: 1.5)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: gold ? c.goldSoft : c.brandSoft, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 20, color: gold ? c.goldInk : c.brand),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                Text(desc, style: TextStyle(fontSize: 13, color: c.muted)),
              ]),
            ),
            if (selected) Icon(Icons.check_circle_rounded, color: c.brand, size: 22),
          ]),
        ),
      ),
    );
  }
}
