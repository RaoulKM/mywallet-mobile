import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;

import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../ui/blocks.dart';
import '../ui/keypad.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

enum _LookupState { loading, done, error }

class _Lookup {
  _Lookup(this.phone, this.state, {this.data, this.message});
  final String phone;
  final _LookupState state;
  final RecipientLookup? data;
  final String? message;
}

/// Send money: recent recipients, native contact picker, live MoMo name lookup,
/// "I confirm the recipient" tick, then the secret code.
class TransferScreen extends StatefulWidget {
  const TransferScreen({super.key, this.asTab = false});
  final bool asTab;
  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  String phone = '';
  String amount = '';
  final note = TextEditingController();
  TransferPreview? preview;
  String error = '';
  bool busy = false;
  bool confirmed = false;
  _Lookup? lookup;
  Timer? _debounce;
  Timer? _feeDebounce;
  TransferPreview? estimate;
  List<RecentRecipient>? recents;
  bool recentsLoading = true;
  int _version = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = AppScope.of(context).dataVersion;
    if (v != _version) {
      _version = v;
      _loadRecents();
    }
  }

  Future<void> _loadRecents() async {
    try {
      final l = listOf(await Api.instance.get('/transfers/recipients/recent')).map(RecentRecipient.new).toList();
      if (mounted) setState(() => recents = l);
    } catch (_) {
      if (mounted) setState(() => recents ??= const []);
    } finally {
      if (mounted) setState(() => recentsLoading = false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _feeDebounce?.cancel();
    note.dispose();
    super.dispose();
  }

  void setPhone(String v) {
    setState(() => phone = v);
    _debounce?.cancel();
    if (v.length != 9) return;
    if (!Fmt.isMtn(v)) {
      setState(() => lookup = _Lookup(v, _LookupState.error, message: AppScope.read(context).t('errors.OPERATOR_NOT_SUPPORTED')));
      return;
    }
    setState(() => lookup = _Lookup(v, _LookupState.loading));
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final app = AppScope.read(context);
      try {
        final res = await Api.instance.get('/transfers/recipient${Api.qs({'phone': Fmt.toMsisdn(v)})}');
        if (mounted && phone == v) setState(() => lookup = _Lookup(v, _LookupState.done, data: RecipientLookup((res as Map).cast<String, dynamic>())));
        _estimateSoon();
      } catch (e) {
        if (mounted && phone == v) setState(() => lookup = _Lookup(v, _LookupState.error, message: app.i18n.errorMessage(e)));
      }
    });
  }

  _Lookup? get current => lookup != null && lookup!.phone == phone && phone.length == 9 ? lookup : null;
  RecipientLookup? get found => current?.state == _LookupState.done ? current!.data : null;
  bool get blocked => current == null || current!.state != _LookupState.done || found?.momoStatus == 'not_found';

  Future<void> pickContact() async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    setState(() => error = '');
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final st = await FlutterContacts.permissions.request(PermissionType.read);
        if (st != PermissionStatus.granted && st != PermissionStatus.limited) {
          if (mounted) setState(() => error = app.t('mobile.contactsDenied'));
          return;
        }
      }
      final c = await FlutterContacts.native.showPicker(properties: {ContactProperty.name, ContactProperty.phone});
      if (c == null) return;
      final local = c.phones.map((p) => Fmt.localDigits(p.normalizedNumber ?? p.number)).firstWhere((d) => d.isNotEmpty, orElse: () => '');
      if (local.isEmpty) {
        if (mounted) setState(() => error = app.t('transfer.contactNoPhone'));
        return;
      }
      setPhone(local);
    } catch (_) {
      // The person closed the picker.
    }
  }

  Future<void> check() async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => error = '');
    if (phone.length != 9) return setState(() => error = app.t('errors.INVALID_PHONE'));
    if (amount.isEmpty || blocked) return;
    setState(() => busy = true);
    try {
      final res = await Api.instance.post('/transfers/preview', {'recipient_phone': Fmt.toMsisdn(phone), 'amount': int.parse(amount)});
      setState(() {
        preview = TransferPreview((res as Map).cast<String, dynamic>());
        confirmed = false;
      });
    } catch (e) {
      setState(() => error = app.i18n.errorMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> send() async {
    final app = AppScope.read(context);
    final p = preview!;
    String? reference;
    final ok = await confirmPin(context, onConfirm: (proof) async {
      final res = await Api.instance.post('/transfers', {
        'recipient_phone': p.recipientPhone,
        'amount': p.amount,
        'note': note.text.trim().isEmpty ? null : note.text.trim(),
        ...proof,
      });
      reference = dataOf(res)['reference'] as String;
    });
    if (!ok || reference == null || !mounted) return;
    app.bump();
    setState(() {
      preview = null;
      phone = '';
      amount = '';
      note.clear();
      lookup = null;
      confirmed = false;
    });
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TransferStatusScreen(reference: reference!)));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final locked = app.user?.sensitiveOpsLockedUntil;
    final p = preview;
    return PopScope(
      canPop: p == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => preview = null);
      },
      child: PageScaffold(
        header: PageHeader(
          title: p != null ? app.t('transfer.confirmTitle') : app.t('transfer.title'),
          back: !widget.asTab && p == null,
          onBack: p != null ? () => setState(() => preview = null) : null,
        ),
        bottom: p == null ? _continueBar(app, locked != null) : null,
        children: [
          if (locked != null) AlertBox(app.t('profile.securityLock', {'date': Fmt.dateTime(locked, app.locale)}), kind: AlertKind.warning),
          if (p == null) ..._form(app, locked != null) else ..._confirm(app, p),
        ],
      ),
    );
  }

  List<Widget> _form(dynamic app, bool locked) {
    final c = MW.of(context);
    final me = AppScope.of(context).user?.phone;
    final list = (recents ?? const <RecentRecipient>[]).where((r) => r.phone != me).toList();
    final count = list.length + (kIsWeb ? 0 : 1);
    final est = estimate != null && estimate!.recipientPhone == Fmt.toMsisdn(phone) && estimate!.amount == double.tryParse(amount) ? estimate : null;

    Widget bubble({required Widget avatar, required String label, required bool on, required VoidCallback onTap}) => InkWell(
          borderRadius: BorderRadius.circular(40),
          onTap: onTap,
          child: SizedBox(
            width: 70,
            child: Column(children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? c.brandSoft : c.field,
                  border: Border.all(color: on ? c.brand : Colors.transparent, width: 2),
                ),
                alignment: Alignment.center,
                child: avatar,
              ),
              const SizedBox(height: 6),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c.ink)),
            ]),
          ),
        );

    return [
      // Recent contacts (scrollable circles, as in the mockup)
      MWCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 0, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(children: [
              Expanded(child: Text(app.t('transfer.recents'), style: display(size: 15, color: c.ink))),
              if (count > 4)
                Row(children: [
                  Text(app.t('mobile.scroll'), style: TextStyle(fontSize: 12, color: c.muted)),
                  Icon(Icons.chevron_right_rounded, size: 18, color: c.muted),
                ]),
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 82,
            child: recentsLoading && recents == null
                ? ListView(scrollDirection: Axis.horizontal, children: const [
                    Skel(width: 58, height: 58, radius: 29),
                    SizedBox(width: 12),
                    Skel(width: 58, height: 58, radius: 29),
                    SizedBox(width: 12),
                    Skel(width: 58, height: 58, radius: 29),
                  ])
                : ShaderMask(
                    shaderCallback: (r) => const LinearGradient(
                      colors: [Colors.black, Colors.black, Colors.transparent],
                      stops: [0, .86, 1],
                    ).createShader(r),
                    blendMode: BlendMode.dstIn,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(right: 24),
                      itemCount: count,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, index) {
                        // No contact picker in a browser: the list starts with the recents.
                        if (kIsWeb) index += 1;
                        if (index == 0) {
                          return bubble(
                            avatar: Icon(Icons.contacts_outlined, size: 22, color: c.brand),
                            label: app.t('mobile.contacts'),
                            on: false,
                            onTap: pickContact,
                          );
                        }
                        final r = list[index - 1];
                        final local = Fmt.localDigits(r.phone);
                        final ini = Fmt.initialsOf(r.name);
                        final first = r.name == null ? Fmt.phone(r.phone).substring(5) : _shortName(r.name!);
                        return bubble(
                          avatar: ini.isEmpty
                              ? Icon(Icons.person_outline_rounded, size: 22, color: c.brand)
                              : Text(ini, style: display(size: 15, color: c.brand)),
                          label: first,
                          on: local == phone,
                          onTap: () => setPhone(local),
                        );
                      },
                    ),
                  ),
          ),
        ]),
      ),

      // Recipient, amount, reason
      MWCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          NumField(label: app.t('transfer.recipient'), kind: NumKind.phone, value: phone, onChanged: setPhone),
          if (current != null) ...[const SizedBox(height: 10), _RecipientStatus(lookup: current!)],
          const SizedBox(height: 16),
          NumField(label: app.t('transfer.amount'), kind: NumKind.amount, value: amount, onChanged: setAmount),
          const SizedBox(height: 10),
          Row(children: [
            for (final (i, q) in const [5000, 10000, 25000, 50000].indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Material(
                  color: amount == '$q' ? c.brand : c.field,
                  shape: StadiumBorder(side: BorderSide(color: amount == '$q' ? c.brand : c.line)),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => setAmount('$q'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(Fmt.amountOnly(q, app.locale),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: amount == '$q' ? Colors.white : c.ink)),
                    ),
                  ),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 16),
          MWTextField(
              label: '${app.t('transfer.note')} (${app.t('common.optional')})', hint: app.t('transfer.notePlaceholder'), controller: note, maxLength: 140),
          if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
        ]),
      ),

      // Fees and total, filled as soon as the number and amount are valid
      MWCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(children: [
          _feeLine(c, app.t('mobile.feeMyWallet'), est == null ? '—' : Fmt.money(est.fee, app.locale, est.currency)),
          Divider(height: 1, color: c.line),
          _feeLine(c, app.t('mobile.totalDebited'), est == null ? '—' : Fmt.money(est.total, app.locale, est.currency), strong: true),
        ]),
      ),
    ];
  }

  Widget _feeLine(MW c, String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13.5, color: c.muted))),
          Text(value, style: display(size: 14, color: c.ink, weight: strong ? FontWeight.w600 : FontWeight.w500)),
        ]),
      );

  static String _shortName(String name) {
    final p = name.trim().split(RegExp(r'\s+'));
    if (p.length < 2) return p.first;
    return '${p.first} ${p[1][0]}.';
  }

  void setAmount(String v) {
    setState(() => amount = v);
    _estimateSoon();
  }

  /// Silent preview to show the fee and total before "Continue".
  void _estimateSoon() {
    _feeDebounce?.cancel();
    if (phone.length != 9 || amount.isEmpty || !Fmt.isMtn(phone)) return;
    final ph = phone, am = amount;
    _feeDebounce = Timer(const Duration(milliseconds: 450), () async {
      try {
        final res = await Api.instance.post('/transfers/preview', {'recipient_phone': Fmt.toMsisdn(ph), 'amount': int.parse(am)});
        if (mounted && phone == ph && amount == am) setState(() => estimate = TransferPreview((res as Map).cast<String, dynamic>()));
      } catch (_) {
        // Limits or validation errors are shown when the person presses "Continue".
      }
    });
  }

  Widget _continueBar(dynamic app, bool locked) {
    final c = MW.of(context);
    return Container(
      color: c.ground,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: SafeArea(
        top: false,
        child: Btn(
          needsNetwork: true,
          icon: Icons.chevron_right_rounded,
          label: app.t('common.continue'),
          loading: busy,
          onPressed: amount.isEmpty || phone.length != 9 || blocked || locked ? null : check,
        ),
      ),
    );
  }

  List<Widget> _confirm(dynamic app, TransferPreview p) {
    final c = MW.of(context);
    final name = found?.name ?? p.recipientName;
    final locale = AppScope.of(context).locale;
    return [
      FadeIn(
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(24)),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.gold, borderRadius: BorderRadius.circular(18)),
              child: name != null
                  ? Text(Fmt.initialsOf(name), style: display(size: 18, color: const Color(0xFF0B4A2F)))
                  : const Icon(Icons.phone_iphone_rounded, color: Color(0xFF0B4A2F)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.t('transfer.to'), style: TextStyle(fontSize: 13, color: c.muted)),
                Text(name ?? Fmt.phone(p.recipientPhone), style: display(size: 18, color: c.ink)),
                const SizedBox(height: 2),
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (name != null) Text('${Fmt.phone(p.recipientPhone)} · ', style: TextStyle(fontSize: 13, color: c.muted)),
                  if (found?.momoStatus == 'found' || p.isMyWalletUser) ...[
                    Icon(Icons.check_rounded, size: 14, color: c.brand),
                    const SizedBox(width: 3),
                    Text(found?.momoStatus == 'found' ? app.t('transfer.momoVerified') : app.t('transfer.recipientFound'),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.brand)),
                  ] else
                    Text(app.t('transfer.recipientExternal'), style: TextStyle(fontSize: 13, color: c.muted)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
      MWCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Column(children: [
          InfoRow(label: app.t('transfer.recipientGets'), child: Text(Fmt.money(p.amount, locale, p.currency))),
          InfoRow(label: app.t('common.fee'), child: Text(Fmt.money(p.fee, locale, p.currency))),
          if (note.text.trim().isNotEmpty) InfoRow(label: app.t('transfer.note'), child: Text(note.text.trim())),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(children: [
              Expanded(child: Text(app.t('transfer.youPay'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
              Text(Fmt.money(p.total, locale, p.currency), style: display(size: 22, color: c.brand)),
            ]),
          ),
        ]),
      ),
      Material(
        color: confirmed ? c.brandSoft : c.goldSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: confirmed ? c.brand : c.gold, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => confirmed = !confirmed),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
            child: Row(children: [
              Checkbox(value: confirmed, onChanged: (v) => setState(() => confirmed = v ?? false)),
              Expanded(
                child: Text(
                  name != null ? app.t('transfer.confirmName', {'name': name}) : app.t('transfer.confirmNumber', {'phone': Fmt.phone(p.recipientPhone)}),
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
        ),
      ),
      AlertBox(app.t('transfer.howItWorks'), kind: AlertKind.info),
      Row(children: [
        Expanded(flex: 2, child: Btn(label: app.t('common.back'), kind: BtnKind.secondary, onPressed: () => setState(() => preview = null))),
        const SizedBox(width: 10),
        Expanded(
            flex: 3,
            child: Btn(
                needsNetwork: true, label: app.t('transfer.send', {'amount': Fmt.money(p.amount, locale, p.currency)}), onPressed: confirmed ? send : null)),
      ]),
      if (!confirmed) Text(app.t('transfer.mustConfirm'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.muted)),
    ];
  }
}

/// The MoMo account holder's name, shown live under the number.
class _RecipientStatus extends StatelessWidget {
  const _RecipientStatus({required this.lookup});
  final _Lookup lookup;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    Widget box(Color bg, Color fg, IconData icon, String text) => FadeIn(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 17, color: fg),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: fg))),
            ]),
          ),
        );
    switch (lookup.state) {
      case _LookupState.loading:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.brand)),
            const SizedBox(width: 10),
            Expanded(child: Text(app.t('transfer.lookup'), style: TextStyle(fontSize: 13.5, color: c.muted))),
          ]),
        );
      case _LookupState.error:
        return box(c.dangerSoft, c.danger, Icons.error_outline_rounded, lookup.message ?? '');
      case _LookupState.done:
        final d = lookup.data!;
        if (d.momoStatus == 'not_found') return box(c.dangerSoft, c.danger, Icons.error_outline_rounded, app.t('transfer.momoNotFound'));
        if (d.name == null) return box(c.goldSoft, c.goldInk, Icons.warning_amber_rounded, app.t('transfer.momoUnavailable'));
        return FadeIn(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.brand.withValues(alpha: .25))),
            child: Row(children: [
              CircleAvatar(radius: 20, backgroundColor: c.gold, child: Text(Fmt.initialsOf(d.name), style: display(size: 14, color: const Color(0xFF0B4A2F)))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.name!, style: display(size: 15.5, color: c.ink)),
                  Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Icon(Icons.check_rounded, size: 13, color: c.brand),
                    const SizedBox(width: 3),
                    Text(d.momoStatus == 'found' ? app.t('transfer.momoVerified') : app.t('transfer.recipientFound'),
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.brand)),
                    if (d.momoStatus == 'found' && d.isMyWalletUser)
                      Text(' · ${app.t('transfer.recipientFound')}', style: TextStyle(fontSize: 12.5, color: c.muted)),
                  ]),
                ]),
              ),
            ]),
          ),
        );
    }
  }
}

// ---------------------------------------------------------------- Transfer status

class TransferStatusScreen extends StatefulWidget {
  const TransferStatusScreen({super.key, required this.reference});
  final String reference;
  @override
  State<TransferStatusScreen> createState() => _TransferStatusScreenState();
}

class _TransferStatusScreenState extends State<TransferStatusScreen> with Loadable<TransferStatusScreen, Transfer> {
  final _poll = Poller();
  bool dl = false;
  String dlError = '';
  String? _last;

  @override
  Future<Transfer> fetch() async {
    final tr = Transfer(dataOf(await Api.instance.get('/transfers/${widget.reference}')));
    _poll.update(!tr.isFinal, reload);
    if (_last != null && _last != tr.status && mounted) AppScope.read(context).bump();
    _last = tr.status;
    return tr;
  }

  @override
  void dispose() {
    _poll.stop();
    super.dispose();
  }

  Future<void> receipt(Transfer tr) async {
    setState(() {
      dl = true;
      dlError = '';
    });
    try {
      await downloadAndOpen(context, '/receipts/${tr.reference}?format=pdf', 'receipt-${tr.reference}.pdf');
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
    final tr = data;
    if (tr == null) {
      return PageScaffold(
        header: PageHeader(title: app.t('history.detailTitle'), back: true),
        children: [if (error != null) LoadError(error: error!, onRetry: reload) else const SkelDetail()],
      );
    }
    final me = app.user?.phone;
    final incoming = me != null && tr.senderPhone != me && tr.recipientPhone == me;
    final name = tr.recipientName ?? Fmt.phone(tr.recipientPhone);
    final vars = {
      'amount': Fmt.money(tr.status.startsWith('refund') ? tr.total : tr.amount, app.locale, tr.currency),
      'name': name,
      'n': tr.attempts < 1 ? 1 : tr.attempts,
    };
    final tone = switch (tr.status) {
      'pending' => Tone.phone,
      'collected' || 'disbursing' => Tone.progress,
      'successful' => Tone.ok,
      'expired' => Tone.expired,
      'refund_pending' || 'refunded' => Tone.refund,
      _ => Tone.fail,
    };
    const steps = ['pending', 'collected', 'disbursing', 'successful'];
    final current = steps.indexOf(tr.status);

    return PageScaffold(
      header: PageHeader(title: app.t('nav.transfer'), back: true),
      onRefresh: reload,
      children: [
        StatusHero(
          tone: tone,
          warn: tr.status == 'refund_failed',
          title: app.t('transfer.status.${tr.status}.title'),
          text: app.t('transfer.status.${tr.status}.text', vars),
          amount: Fmt.money(tr.amount, app.locale, tr.currency),
        ),
        if (tr.status == 'pending') MomoApproveGuide(amount: Fmt.money(tr.total, app.locale, tr.currency)),
        if (current >= 0)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < current || tr.status == 'successful'
                          ? c.brand
                          : i == current
                              ? c.gold
                              : c.line,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(app.t('status.${steps[i]}'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: i <= current ? c.ink : c.muted)),
                ]),
              ),
            ],
          ]),
        MWCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(children: [
            InfoRow(label: app.t('common.status'), child: StatusBadge(tr.status)),
            InfoRow(
                label: app.t('common.reference'),
                child: SelectableText(tr.reference, style: const TextStyle(fontSize: 13, letterSpacing: .4, fontFeatures: [FontFeature.tabularFigures()]))),
            InfoRow(label: app.t('transfer.to'), child: Text('${tr.recipientName != null ? '${tr.recipientName} · ' : ''}${Fmt.phone(tr.recipientPhone)}')),
            if (!incoming) InfoRow(label: app.t('common.fee'), child: Text(Fmt.money(tr.fee, app.locale, tr.currency))),
            if (!incoming) InfoRow(label: app.t('transfer.youPay'), child: Text(Fmt.money(tr.total, app.locale, tr.currency))),
            if (tr.note != null && tr.note!.isNotEmpty) InfoRow(label: app.t('transfer.note'), child: Text(tr.note!)),
            InfoRow(label: app.t('common.date'), last: tr.refunds.isEmpty, child: Text(Fmt.dateTime(tr.createdAt, app.locale))),
            for (final r in tr.refunds)
              InfoRow(
                label: app.t('status.refunded'),
                last: r == tr.refunds.last,
                child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, alignment: WrapAlignment.end, spacing: 6, children: [
                  Text(Fmt.money(r['amount'] is num ? r['amount'] as num : double.tryParse('${r['amount']}') ?? 0, app.locale, tr.currency)),
                  StatusBadge(r['status'] == 'successful'
                      ? 'refunded'
                      : r['status'] == 'pending'
                          ? 'refund_pending'
                          : 'refund_failed'),
                ]),
              ),
          ]),
        ),
        if (!tr.isFinal) Text(app.t('transfer.autoRefresh'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
        if (tr.status == 'successful' || tr.status == 'refunded')
          Btn(label: app.t('transfer.receipt'), kind: BtnKind.secondary, icon: Icons.description_outlined, loading: dl, onPressed: () => receipt(tr)),
        if (dlError.isNotEmpty) AlertBox(dlError),
        Btn(label: app.t('common.backHome'), onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst)),
      ],
    );
  }
}
