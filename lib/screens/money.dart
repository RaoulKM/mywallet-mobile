import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../ui/blocks.dart';
import '../ui/keypad.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'savings.dart';

/// Horizontal list of savings pots to choose from.
class PotPicker extends StatelessWidget {
  const PotPicker({super.key, required this.pots, required this.value, required this.onChanged, required this.label, this.disabledIds = const {}});
  final List<SavingsAccount> pots;
  final String value;
  final ValueChanged<String> onChanged;
  final String label;
  final Set<String> disabledIds;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
      const SizedBox(height: 8),
      SizedBox(
        height: 92,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: pots.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            final p = pots[i];
            final on = p.id == value;
            final disabled = disabledIds.contains(p.id);
            return Opacity(
              opacity: disabled ? .45 : 1,
              child: Material(
                color: on ? c.brandSoft : c.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: on ? c.brand : c.line, width: 1.5)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: disabled ? null : () => onChanged(p.id),
                  child: Container(
                    width: 168,
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Row(children: [
                        Icon(p.isBloquee && p.isLocked ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
                            size: 14, color: p.isBloquee ? c.goldInk : c.brand),
                        const SizedBox(width: 5),
                        Expanded(
                            child:
                                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
                        if (on) Icon(Icons.check_circle_rounded, size: 18, color: c.brand),
                      ]),
                      Text(app.mask(Fmt.money(p.balance, app.locale, p.currency)), style: display(size: 16, color: c.ink, weight: FontWeight.w600)),
                      Text(
                        disabled && p.unlockDate != null
                            ? app.t('withdraw.lockedUntil', {'date': Fmt.date(p.unlockDate, app.locale)})
                            : (p.isBloquee ? app.t('savings.bloquee') : app.t('savings.libre')),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- Deposit

class DepositScreen extends StatefulWidget {
  const DepositScreen({super.key, this.potId});
  final String? potId;
  @override
  State<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends State<DepositScreen> with Loadable<DepositScreen, List<SavingsAccount>> {
  String pot = '';
  String amount = '';
  String err = '';
  bool busy = false;

  @override
  Future<List<SavingsAccount>> fetch() async {
    final l = listOf(await Api.instance.get('/savings')).map(SavingsAccount.new).where((p) => p.isActive).toList();
    if (pot.isEmpty && l.isNotEmpty) pot = l.any((p) => p.id == widget.potId) ? widget.potId! : l.first.id;
    return l;
  }

  Future<void> submit() async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    if (!Fmt.isMtn(app.user?.phone)) return setState(() => err = app.t('errors.OPERATOR_NOT_SUPPORTED'));
    setState(() {
      busy = true;
      err = '';
    });
    try {
      final res = await Api.instance.post('/savings/$pot/deposits', {'amount': int.parse(amount)});
      app.bump();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => OperationScreen(reference: dataOf(res)['reference'] as String)));
    } catch (e) {
      setState(() {
        err = app.i18n.errorMessage(e);
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final pots = data ?? const [];
    return PageScaffold(
      header: PageHeader(title: app.t('deposit.title'), subtitle: app.t('deposit.subtitle'), back: true),
      children: [
        if (data == null && loading)
          const SkelForm()
        else if (data == null && error != null)
          LoadError(error: error!, onRetry: reload)
        else if (pots.isEmpty)
          EmptyState(
            icon: Icons.savings_outlined,
            title: app.t('home.noSavings'),
            text: app.t('home.noSavingsText'),
            action: Btn(
              label: app.t('home.createSavings'),
              icon: Icons.add_rounded,
              onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SavingsFormScreen())),
            ),
          )
        else
          MWCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PotPicker(pots: pots, value: pot, onChanged: (v) => setState(() => pot = v), label: app.t('deposit.pot')),
              const SizedBox(height: 18),
              NumField(
                label: app.t('deposit.amount'),
                kind: NumKind.amount,
                value: amount,
                autofocus: widget.potId != null,
                hint: app.t('deposit.min', {'min': Fmt.money(100, app.locale)}),
                onChanged: (v) => setState(() => amount = v),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in [5000, 10000, 25000, 50000])
                  Chip2(label: Fmt.money(v, app.locale), selected: amount == '$v', onTap: () => setState(() => amount = '$v')),
              ]),
              const SizedBox(height: 16),
              AlertBox(app.t('transfer.status.pending.title'), kind: AlertKind.info, icon: Icons.phone_iphone_rounded),
              if (err.isNotEmpty) ...[const SizedBox(height: 12), AlertBox(err)],
              const SizedBox(height: 16),
              Btn(
                needsNetwork: true,
                label: app.t('deposit.submit', {'amount': amount.isEmpty ? '' : Fmt.money(int.parse(amount), app.locale)}),
                loading: busy,
                onPressed: amount.isEmpty || pot.isEmpty ? null : submit,
              ),
            ]),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Withdraw

class WithdrawScreen extends StatefulWidget {
  const WithdrawScreen({super.key, this.potId});
  final String? potId;
  @override
  State<WithdrawScreen> createState() => _WithdrawScreenState();
}

class _WithdrawScreenState extends State<WithdrawScreen> with Loadable<WithdrawScreen, List<SavingsAccount>> {
  String pot = '';
  String amount = '';

  @override
  Future<List<SavingsAccount>> fetch() async {
    final l = listOf(await Api.instance.get('/savings')).map(SavingsAccount.new).where((p) => p.isActive).toList();
    final ok = l.where((p) => p.canWithdraw).toList();
    if (pot.isEmpty && ok.isNotEmpty) pot = ok.any((p) => p.id == widget.potId) ? widget.potId! : ok.first.id;
    return l;
  }

  Future<void> confirm(SavingsAccount selected) async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    if (!Fmt.isMtn(app.user?.phone)) {
      toast(context, app.t('errors.OPERATOR_NOT_SUPPORTED'));
      return;
    }
    final c = MW.of(context);
    String? reference;
    final ok = await confirmPin(
      context,
      summary: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          InfoRow(label: app.t('withdraw.pot'), child: Text(selected.name)),
          InfoRow(label: app.t('common.amount'), child: Text(Fmt.money(int.parse(amount), app.locale))),
          InfoRow(label: 'MoMo', last: true, child: Text(Fmt.phone(app.user?.phone))),
        ]),
      ),
      onConfirm: (proof) async {
        final res = await Api.instance.post('/savings/$pot/withdrawals', {'amount': int.parse(amount), ...proof});
        reference = dataOf(res)['reference'] as String;
      },
    );
    if (ok && reference != null && mounted) {
      app.bump();
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => OperationScreen(reference: reference!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final pots = data ?? const [];
    final withdrawable = pots.where((p) => p.canWithdraw).toList();
    final selected = pots.where((p) => p.id == pot).firstOrNull;
    final tooMuch = selected != null && amount.isNotEmpty && int.parse(amount) > selected.balance;
    final locked = app.user?.sensitiveOpsLockedUntil;
    return PageScaffold(
      header: PageHeader(title: app.t('withdraw.title'), subtitle: app.t('withdraw.subtitle', {'phone': Fmt.phone(app.user?.phone)}), back: true),
      children: [
        if (locked != null) AlertBox(app.t('profile.securityLock', {'date': Fmt.dateTime(locked, app.locale)}), kind: AlertKind.warning),
        if (data == null && loading)
          const SkelForm()
        else if (data == null && error != null)
          LoadError(error: error!, onRetry: reload)
        else if (withdrawable.isEmpty)
          EmptyState(icon: Icons.lock_outline_rounded, title: app.t('withdraw.noWithdrawable'))
        else
          MWCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PotPicker(
                pots: pots,
                value: pot,
                label: app.t('withdraw.pot'),
                disabledIds: pots.where((p) => !p.canWithdraw).map((p) => p.id).toSet(),
                onChanged: (v) => setState(() => pot = v),
              ),
              const SizedBox(height: 18),
              NumField(
                label: app.t('withdraw.amount'),
                kind: NumKind.amount,
                value: amount,
                error: tooMuch ? app.t('errors.INSUFFICIENT_BALANCE') : null,
                hintWidget: selected == null
                    ? null
                    : Row(children: [
                        Expanded(child: Text(app.t('withdraw.max', {'amount': app.mask(Fmt.money(selected.balance, app.locale))}))),
                        LinkText(app.t('withdraw.all'), size: 13, onTap: () => setState(() => amount = '${selected.balance.floor()}')),
                      ]),
                onChanged: (v) => setState(() => amount = v),
              ),
              const SizedBox(height: 18),
              Btn(
                needsNetwork: true,
                label: app.t('withdraw.submit', {'amount': amount.isEmpty ? '' : Fmt.money(int.parse(amount), app.locale)}),
                onPressed: amount.isEmpty || tooMuch || locked != null || selected == null ? null : () => confirm(selected),
              ),
            ]),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Operation status (deposit / withdrawal)

class OperationScreen extends StatefulWidget {
  const OperationScreen({super.key, required this.reference});
  final String reference;
  @override
  State<OperationScreen> createState() => _OperationScreenState();
}

class _OperationScreenState extends State<OperationScreen> with Loadable<OperationScreen, SavingsTransaction> {
  final _poll = Poller();
  bool dl = false;
  String dlError = '';
  String? _lastStatus;

  @override
  Future<SavingsTransaction> fetch() async {
    final tx = SavingsTransaction(dataOf(await Api.instance.get('/savings-transactions/${widget.reference}')));
    _poll.update(tx.status == 'pending', reload);
    if (_lastStatus != null && _lastStatus != tx.status && mounted) AppScope.read(context).bump();
    _lastStatus = tx.status;
    return tx;
  }

  @override
  void dispose() {
    _poll.stop();
    super.dispose();
  }

  Future<void> receipt(SavingsTransaction tx) async {
    setState(() {
      dl = true;
      dlError = '';
    });
    try {
      await downloadAndOpen(context, '/receipts/${tx.reference}?format=pdf', 'receipt-${tx.reference}.pdf');
    } catch (e) {
      if (mounted) setState(() => dlError = AppScope.read(context).i18n.errorMessage(e));
    } finally {
      if (mounted) setState(() => dl = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final tx = data;
    if (tx == null) {
      return PageScaffold(
        header: PageHeader(title: app.t('history.detailTitle'), back: true),
        children: [if (error != null) LoadError(error: error!, onRetry: reload) else const SkelDetail()],
      );
    }
    final amount = Fmt.money(tx.amount, app.locale, tx.currency);
    final dep = tx.isDeposit;
    final tone = switch (tx.status) {
      'pending' => dep ? Tone.phone : Tone.progress,
      'successful' => Tone.ok,
      'expired' => Tone.expired,
      _ => Tone.fail,
    };
    var text = app.t('op.status.${tx.status}.text');
    if (tx.status == 'pending') text = dep ? app.t('op.depositPending', {'amount': amount}) : app.t('op.withdrawPending', {'amount': amount});
    if (tx.status == 'successful') text = dep ? app.t('op.depositDone', {'amount': amount}) : app.t('op.withdrawDone', {'amount': amount});
    if (!dep && (tx.status == 'failed' || tx.status == 'expired')) text = app.t('op.withdrawFailed');

    return PageScaffold(
      header: PageHeader(title: dep ? app.t('savings.txType.deposit') : app.t('savings.txType.withdrawal'), back: true),
      onRefresh: reload,
      children: [
        StatusHero(tone: tone, title: app.t('op.status.${tx.status}.title'), text: text, amount: amount),
        if (dep && tx.status == 'pending') MomoApproveGuide(amount: amount),
        MWCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(children: [
            InfoRow(label: app.t('common.status'), child: StatusBadge(tx.status)),
            InfoRow(
                label: app.t('common.reference'),
                child: SelectableText(tx.reference, style: const TextStyle(fontSize: 13, letterSpacing: .4, fontFeatures: [FontFeature.tabularFigures()]))),
            InfoRow(label: dep ? app.t('savings.txType.deposit') : app.t('savings.txType.withdrawal'), child: Text(Fmt.phone(tx.msisdn))),
            if (tx.fee > 0) InfoRow(label: app.t('common.fee'), child: Text(Fmt.money(tx.fee, app.locale, tx.currency))),
            if (tx.balanceAfter != null) InfoRow(label: app.t('savings.balance'), child: Text(app.mask(Fmt.money(tx.balanceAfter!, app.locale, tx.currency)))),
            InfoRow(
                label: app.t('common.date'), last: tx.failureReason == null || tx.status == 'successful', child: Text(Fmt.dateTime(tx.createdAt, app.locale))),
            if (tx.failureReason != null && tx.status != 'successful') InfoRow(label: 'MoMo', last: true, child: Text(tx.failureMessage ?? tx.failureReason!)),
          ]),
        ),
        if (tx.status == 'pending') Text(app.t('transfer.autoRefresh'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
        if (tx.status == 'successful')
          Btn(label: app.t('transfer.receipt'), kind: BtnKind.secondary, icon: Icons.description_outlined, loading: dl, onPressed: () => receipt(tx)),
        if (dlError.isNotEmpty) AlertBox(dlError),
        Btn(label: app.t('common.backHome'), onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst)),
      ],
    );
  }
}
