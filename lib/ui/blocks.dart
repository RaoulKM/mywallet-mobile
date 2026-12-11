import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/save/save_file.dart';

import '../core/api.dart';
import '../core/biometric.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/scope.dart';
import 'keypad.dart';
import 'theme.dart';
import 'widgets.dart';

/// Loads data for a screen; reloads when an operation happens elsewhere or the language changes.
mixin Loadable<W extends StatefulWidget, T> on State<W> {
  T? data;
  Object? error;
  bool loading = true;
  int _version = -1;
  String _locale = '';

  Future<T> fetch();

  Future<void> reload() async {
    if (!mounted) return;
    setState(() => loading = true);
    try {
      final d = await fetch();
      if (!mounted) return;
      setState(() {
        data = d;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    if (app.dataVersion != _version || app.locale != _locale) {
      _version = app.dataVersion;
      _locale = app.locale;
      scheduleMicrotask(reload);
    }
  }
}

/// Polls [action] every [every] while [active] is true (MoMo statuses).
class Poller {
  Timer? _t;
  void update(bool active, Future<void> Function() action, {Duration every = const Duration(seconds: 3)}) {
    if (active && _t == null) {
      _t = Timer.periodic(every, (_) => action());
    } else if (!active) {
      stop();
    }
  }

  void stop() {
    _t?.cancel();
    _t = null;
  }
}

// ---------------------------------------------------------------- PIN confirm

/// Asks for the 4-digit secret code (4 boxes + keypad), auto-submits on the 4th digit.
Future<bool> confirmPin(
  BuildContext context, {
  required Future<void> Function(Map<String, String> proof) onConfirm,
  String? title,
  String? subtitle,
  Widget? summary,
}) async {
  final app = AppScope.read(context);
  KeypadController.instance.close();
  final ok = await showSheet<bool>(
    context,
    title: title ?? app.t('pin.confirmTitle'),
    builder: (ctx) => _PinConfirmBody(onConfirm: onConfirm, subtitle: subtitle ?? app.t('pin.confirmSubtitle'), summary: summary),
  );
  return ok == true;
}

class _PinConfirmBody extends StatefulWidget {
  const _PinConfirmBody({required this.onConfirm, required this.subtitle, this.summary});
  final Future<void> Function(Map<String, String> proof) onConfirm;
  final String subtitle;
  final Widget? summary;
  @override
  State<_PinConfirmBody> createState() => _PinConfirmBodyState();
}

class _PinConfirmBodyState extends State<_PinConfirmBody> {
  static const length = 4;
  String pin = '';
  String error = '';
  bool busy = false;
  int shake = 0;
  bool bio = false;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    Biometric.instance.enabledFor(app.user?.phone).then((on) async {
      if (!on || !mounted) return;
      setState(() => bio = true);
      // Open the fingerprint prompt straight away; the code stays possible.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) useFingerprint();
    });
  }

  Future<void> useFingerprint() async {
    if (busy) return;
    final app = AppScope.read(context);
    final proof = await Biometric.instance.proof(app.t('bio.confirmReason'));
    if (proof != null && mounted) await _run(proof);
  }

  Future<void> submit(String value) => _run({'pin': value});

  Future<void> _run(Map<String, String> proof) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await widget.onConfirm(proof);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (e is ApiError && e.code == 'BIOMETRIC_INVALID') {
        await Biometric.instance.disable(callApi: false);
        if (mounted) setState(() => bio = false);
      }
      if (!mounted) return;
      setState(() {
        error = AppScope.read(context).i18n.errorMessage(e);
        pin = '';
        shake++;
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.summary != null) ...[widget.summary!, const SizedBox(height: 14)],
        Text(widget.subtitle, style: TextStyle(fontSize: 14, color: c.muted, height: 1.4)),
        const SizedBox(height: 18),
        Shake(
          trigger: shake,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              DigitsEntry(
                length: length,
                value: pin,
                secret: true,
                error: error.isNotEmpty,
                enabled: !busy,
                onChanged: (v) => setState(() {
                  pin = v;
                  if (error.isNotEmpty) error = '';
                }),
                onComplete: submit,
              ),
              if (busy)
                Positioned(
                  top: 18,
                  child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.6, color: c.brand)),
                ),
            ],
          ),
        ),
        if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
        if (bio) ...[
          const SizedBox(height: 16),
          Center(
            child: TextButton.icon(
              onPressed: busy ? null : useFingerprint,
              icon: Icon(Icons.fingerprint_rounded, color: c.brand, size: 26),
              label: Text(AppScope.of(context).t('bio.useFingerprint'), style: TextStyle(color: c.brand, fontWeight: FontWeight.w600, fontSize: 14.5)),
            ),
          ),
        ],
      ],
    );
  }
}

/// Eye button on the balance: asks for the code to show amounts, hides them again on tap.
class BalanceEye extends StatelessWidget {
  const BalanceEye({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final revealed = app.revealed;
    return Material(
      color: Colors.white.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: () {
          if (revealed) {
            app.hideBalance();
          } else {
            confirmPin(
              context,
              title: app.t('balance.revealTitle'),
              subtitle: app.t('balance.revealSubtitle'),
              onConfirm: (proof) async {
                if (proof['pin'] != null) return app.revealBalance(proof['pin']!);
                app.revealTrusted();
              },
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(revealed ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 17, color: Colors.white),
            const SizedBox(width: 6),
            Text(revealed ? app.t('home.hideBalance') : app.t('balance.tapToReveal'),
                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Savings card

class SavingsCard extends StatelessWidget {
  const SavingsCard({super.key, required this.s, required this.onTap});
  final SavingsAccount s;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final locked = s.isBloquee;
    final hidden = !app.revealed;
    return MWCard(
      onTap: onTap,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(locked && s.isLocked ? Icons.lock_outline_rounded : Icons.lock_open_rounded, size: 14, color: locked ? c.goldInk : c.brand),
            const SizedBox(width: 5),
            Flexible(
              child: Text(locked ? app.t('savings.bloquee') : app.t('savings.libre'),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: locked ? c.goldInk : c.brand)),
            ),
            if (!s.isActive) ...[
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(99)),
                child: Text(app.t('savings.closed'), style: TextStyle(fontSize: 11, color: c.muted)),
              ),
            ],
          ]),
          const SizedBox(height: 8),
          Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.25)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(hidden ? '••••••' : Fmt.money(s.balance, app.locale, s.currency), style: display(size: 19, color: c.ink)),
          ),
          const Spacer(),
          if (s.goalAmount != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: (s.progressPercent / 100).clamp(0, 1), minHeight: 6, backgroundColor: c.goldSoft, color: c.gold),
            ),
            const SizedBox(height: 6),
            Text(app.t('savings.goalOf', {'p': s.progressPercent.round(), 'goal': Fmt.money(s.goalAmount!, app.locale, s.currency)}),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: c.muted)),
          ] else
            Text(
              locked && s.unlockDate != null
                  ? (s.isLocked ? app.t('savings.bloqueeHint', {'date': Fmt.date(s.unlockDate, app.locale)}) : app.t('savings.unlocked'))
                  : app.t('savings.libreHint'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
        ],
      ),
    );
  }
}

/// Savings as dark green tiles that scroll sideways (v2 mockup): next tile peeks, dots and arrows.
class SavingsCarousel extends StatefulWidget {
  const SavingsCarousel({super.key, required this.items, required this.onOpen});
  final List<SavingsAccount> items;
  final void Function(SavingsAccount) onOpen;
  @override
  State<SavingsCarousel> createState() => _SavingsCarouselState();
}

class _SavingsCarouselState extends State<SavingsCarousel> {
  final ctrl = PageController(viewportFraction: .8);
  int index = 0;

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void go(int i) => ctrl.animateToPage(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final n = widget.items.length;
    Widget arrow(IconData icon, bool enabled, VoidCallback onTap) => Material(
          color: enabled ? c.surface : c.field,
          shape: CircleBorder(side: BorderSide(color: c.line)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? onTap : null,
            child: SizedBox(width: 34, height: 34, child: Icon(icon, size: 20, color: enabled ? c.ink : c.muted.withValues(alpha: .5))),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 164,
        child: ShaderMask(
          // Right edge fades out: shows there is more to scroll.
          shaderCallback: (r) => LinearGradient(
            colors: [Colors.white, Colors.white, Colors.white.withValues(alpha: index < n - 1 ? 0 : 1)],
            stops: const [0, .86, 1],
          ).createShader(r),
          blendMode: BlendMode.dstIn,
          child: PageView.builder(
            controller: ctrl,
            padEnds: false,
            itemCount: n,
            onPageChanged: (i) => setState(() => index = i),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SavingsTile(s: widget.items[i], onTap: () => widget.onOpen(widget.items[i])),
            ),
          ),
        ),
      ),
      if (n > 1) ...[
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 0; i < n; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.only(right: 5),
              width: i == index ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(color: i == index ? c.brand : c.line, borderRadius: BorderRadius.circular(99)),
            ),
          const Spacer(),
          arrow(Icons.chevron_left_rounded, index > 0, () => go(index - 1)),
          const SizedBox(width: 8),
          arrow(Icons.chevron_right_rounded, index < n - 1, () => go(index + 1)),
        ]),
      ],
    ]);
  }
}

/// One savings pot as a dark green tile.
class SavingsTile extends StatelessWidget {
  const SavingsTile({super.key, required this.s, required this.onTap});
  final SavingsAccount s;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    const lime = Color(0xFFB8E94A);
    const mist = Color(0xFFCFE6D8);
    final hint = s.goalAmount != null
        ? app.t('savings.goalOf', {'p': s.progressPercent.round(), 'goal': Fmt.money(s.goalAmount!, app.locale, s.currency)})
        : s.isBloquee && s.unlockDate != null
            ? (s.isLocked ? app.t('savings.bloqueeHint', {'date': Fmt.date(s.unlockDate, app.locale)}) : app.t('savings.unlocked'))
            : app.t('savings.libreHint');
    return Material(
      color: const Color(0xFF0B4A2F),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(children: [
          Positioned(
            right: -40,
            bottom: -60,
            child: Container(width: 150, height: 150, decoration: BoxDecoration(shape: BoxShape.circle, color: lime.withValues(alpha: .16))),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(s.isBloquee && s.isLocked ? Icons.lock_outline_rounded : Icons.lock_open_rounded, size: 15, color: mist),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w500)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
                  child: Text(s.isBloquee ? app.t('savings.bloquee') : app.t('savings.libre'), style: const TextStyle(color: mist, fontSize: 11)),
                ),
              ]),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: app.revealed ? Fmt.amountOnly(s.balance, app.locale) : '••••••', style: display(size: 26, color: Colors.white)),
                  TextSpan(text: '  ${s.currency == 'XAF' ? 'FCFA' : s.currency}', style: const TextStyle(color: mist, fontSize: 12)),
                ])),
              ),
              const SizedBox(height: 8),
              if (s.goalAmount != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                      value: (s.progressPercent / 100).clamp(0, 1), minHeight: 5, backgroundColor: Colors.white.withValues(alpha: .14), color: lime),
                ),
                const SizedBox(height: 6),
              ],
              Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: mist, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One savings pot as a list row with the piggy bank icon (v2 mockup).
class SavingsRow extends StatelessWidget {
  const SavingsRow({super.key, required this.s, required this.onTap});
  final SavingsAccount s;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final locked = s.isBloquee;
    final hint = s.goalAmount != null
        ? app.t('savings.goalOf', {'p': s.progressPercent.round(), 'goal': Fmt.money(s.goalAmount!, app.locale, s.currency)})
        : locked && s.unlockDate != null
            ? (s.isLocked ? app.t('savings.bloqueeHint', {'date': Fmt.date(s.unlockDate, app.locale)}) : app.t('savings.unlocked'))
            : app.t('savings.libreHint');
    return MWCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: locked ? c.goldSoft : c.brandSoft, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.savings_outlined, size: 22, color: locked ? c.goldInk : c.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(app.revealed ? Fmt.money(s.balance, app.locale, s.currency) : '••••••', style: display(size: 15.5, color: c.ink)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: locked ? c.goldSoft : c.brandSoft, borderRadius: BorderRadius.circular(99)),
              child: Text(locked ? app.t('savings.bloquee') : app.t('savings.libre'),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: locked ? c.goldInk : c.brand)),
            ),
          ]),
        ]),
        if (s.goalAmount != null) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: (s.progressPercent / 100).clamp(0, 1), minHeight: 6, backgroundColor: c.field, color: c.brand),
          ),
        ],
      ]),
    );
  }
}

class SavingsGrid extends StatelessWidget {
  const SavingsGrid({super.key, required this.items, required this.onOpen});
  final List<SavingsAccount> items;
  final void Function(SavingsAccount) onOpen;
  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: .92,
        padding: EdgeInsets.zero,
        children: [for (final s in items) SavingsCard(s: s, onTap: () => onOpen(s))],
      );
}

// ---------------------------------------------------------------- History row

class HistoryRow extends StatelessWidget {
  const HistoryRow({super.key, required this.item, required this.onTap});
  final HistoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final (icon, bg, fg) = switch (item.type) {
      'deposit' => (Icons.arrow_upward_rounded, c.brandSoft, c.brand),
      'withdrawal' => (Icons.arrow_downward_rounded, c.field, c.ink),
      'transfer_out' => (Icons.send_rounded, c.goldSoft, c.goldInk),
      _ => (Icons.call_received_rounded, c.brandSoft, c.brand),
    };
    final positive = item.type == 'deposit' || item.type == 'transfer_in';
    return TxRow(
      icon: icon,
      bg: bg,
      fg: fg,
      title: item.label,
      subtitle: Fmt.dateTime(item.createdAt, app.locale),
      amount: '${positive ? '+' : '−'}${Fmt.money(item.amount, app.locale, item.currency)}',
      positive: positive,
      status: item.status,
      onTap: onTap,
    );
  }
}

class TxRow extends StatelessWidget {
  const TxRow(
      {super.key,
      required this.icon,
      required this.bg,
      required this.fg,
      required this.title,
      required this.subtitle,
      required this.amount,
      required this.positive,
      required this.status,
      required this.onTap});
  final IconData icon;
  final Color bg, fg;
  final String title, subtitle, amount, status;
  final bool positive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(children: [
          Container(
              width: 44, height: 44, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: fg, size: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 12.5, color: c.muted)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(amount, style: display(size: 15, weight: FontWeight.w600, color: positive ? c.brand : c.ink)),
            if (status != 'successful') ...[const SizedBox(height: 4), StatusBadge(status)],
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Status screen

enum Tone { phone, wait, progress, ok, fail, expired, refund }

/// Big animated status block for MoMo operations (pending, success, failure, refund).
class StatusHero extends StatefulWidget {
  const StatusHero({super.key, required this.tone, required this.title, required this.text, this.amount, this.warn = false});
  final Tone tone;
  final String title, text;
  final String? amount;
  final bool warn;
  @override
  State<StatusHero> createState() => _StatusHeroState();
}

class _StatusHeroState extends State<StatusHero> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final (bg, fg, icon, ring) = switch (widget.tone) {
      Tone.phone => (c.goldSoft, c.goldInk, Icons.phone_iphone_rounded, true),
      Tone.wait => (c.goldSoft, c.goldInk, Icons.hourglass_empty_rounded, true),
      Tone.progress => (c.brandSoft, c.brand, Icons.send_rounded, true),
      Tone.ok => (c.brandSoft, c.brand, Icons.check_rounded, false),
      Tone.fail => (c.dangerSoft, c.danger, Icons.close_rounded, false),
      Tone.expired => (c.field, c.muted, Icons.hourglass_empty_rounded, false),
      Tone.refund => (c.infoSoft, c.info, Icons.replay_rounded, false),
    };
    return Column(children: [
      SizedBox(
        width: 112,
        height: 112,
        child: Stack(alignment: Alignment.center, children: [
          if (ring)
            RotationTransition(
              turns: _spin,
              child: CustomPaint(size: const Size(112, 112), painter: _Ring(c.ink.withValues(alpha: .08))),
            ),
          TweenAnimationBuilder<double>(
            key: ValueKey(widget.tone),
            tween: Tween(begin: .7, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(28)),
              child: Icon(widget.warn ? Icons.warning_amber_rounded : icon, size: 36, color: fg),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      Text(widget.title, textAlign: TextAlign.center, style: display(size: 25, color: c.ink)),
      if (widget.amount != null) ...[
        const SizedBox(height: 6),
        Text(widget.amount!, style: display(size: 32, color: c.ink)),
      ],
      const SizedBox(height: 8),
      Text(widget.text, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: c.muted, height: 1.45)),
    ]);
  }
}

class _Ring extends CustomPainter {
  _Ring(this.track);
  final Color track;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 4;
    canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -1.5708,
        1.5708,
        false,
        Paint()
          ..color = const Color(0xFFB8E94A)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4);
  }

  @override
  bool shouldRepaint(covariant _Ring old) => old.track != track;
}

// ---------------------------------------------------------------- Files

/// Downloads a receipt / statement with the session token, saves it and opens it.
Future<void> downloadAndOpen(BuildContext context, String path, String fallbackName) async {
  final app = AppScope.read(context);
  Uint8List bytes;
  String name;
  try {
    (bytes, name) = await Api.instance.download(path, fallbackName);
  } on ApiError catch (e) {
    // Offline: open the copy saved the last time, if there is one.
    final saved = e.code == 'NETWORK' ? Api.instance.cache?.file(path) : null;
    if (saved != null && await openSavedFile(saved)) {
      if (context.mounted) toast(context, app.t('offline.receiptOpened'));
      return;
    }
    rethrow;
  }
  final (opened, where) = await saveAndOpen(bytes, name);
  if (!kIsWeb) Api.instance.cache?.putFile(path, where);
  if (!context.mounted) return;
  if (opened) {
    toast(context, app.t('mobile.fileSaved', {'name': name}));
  } else {
    toast(context, app.t('mobile.openFailed', {'path': where}));
  }
}

// ---------------------------------------------------------------- MoMo approval guide

/// Shown while a MoMo payment waits for the payer: how to approve it (pop-up or *126#).
class MomoApproveGuide extends StatelessWidget {
  const MomoApproveGuide({super.key, required this.amount});
  final String amount;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    Widget step(int n, String text, {Widget? extra}) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.gold, shape: BoxShape.circle),
              child: Text('$n', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0B4A2F))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(text, style: TextStyle(fontSize: 14, height: 1.35, color: c.ink)),
                if (extra != null) ...[const SizedBox(height: 8), extra],
              ]),
            ),
          ]),
        );
    return MWCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.phonelink_ring_rounded, color: c.brand, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(app.t('momo.howTitle'), style: display(size: 16, color: c.ink))),
        ]),
        step(1, app.t('momo.step1', {'amount': amount})),
        step(
          2,
          app.t('momo.step2'),
          extra: kIsWeb
              ? null
              : OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri(scheme: 'tel', path: '*126#')),
                  icon: const Icon(Icons.dialpad_rounded, size: 18),
                  label: Text(app.t('momo.dial')),
                  style: OutlinedButton.styleFrom(foregroundColor: c.brand, side: BorderSide(color: c.brand)),
                ),
        ),
        step(3, app.t('momo.step3')),
      ]),
    );
  }
}
