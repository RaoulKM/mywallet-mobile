import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/scope.dart';
import 'broken_piggy.dart';
import 'theme.dart';

// ---------------------------------------------------------------- Brand

/// Green gradient header with lime circles and the logo watermark (v2 mockup).
class Band extends StatelessWidget {
  const Band({super.key, required this.child, this.padding, this.radius = 28, this.full = false});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.forest,
        gradient: c.dark ? null : MW.headerGradient,
        borderRadius: full ? null : BorderRadius.vertical(bottom: Radius.circular(radius)),
      ),
      clipBehavior: full ? Clip.none : Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -60,
            top: -70,
            child: IgnorePointer(
              child: Container(width: 190, height: 190, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .07))),
            ),
          ),
          Positioned(
            right: -90,
            bottom: -120,
            child: IgnorePointer(
              child: Container(width: 260, height: 260, decoration: BoxDecoration(shape: BoxShape.circle, color: c.gold.withValues(alpha: .22))),
            ),
          ),
          Positioned(
            right: -70,
            top: -24,
            child: IgnorePointer(child: Opacity(opacity: .8, child: Image.asset('assets/images/watermark-light.png', width: 300, fit: BoxFit.contain))),
          ),
          Padding(padding: padding ?? EdgeInsets.zero, child: child),
        ],
      ),
    );
  }
}

class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(size * .3)),
        child: Image.asset('assets/images/logo-mark.png', width: size * .82),
      );
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 20, this.color = Colors.white});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(text: 'My', style: TextStyle(color: color)),
          const TextSpan(text: 'Wallet', style: TextStyle(color: Color(0xFFB8E94A))),
        ]),
        style: display(size: size, weight: FontWeight.w600),
      );
}

/// Full-screen loader built on the logo (app start-up and sign-in).
class LogoLoader extends StatefulWidget {
  const LogoLoader({super.key, this.label});
  final String? label;
  @override
  State<LogoLoader> createState() => _LogoLoaderState();
}

class _LogoLoaderState extends State<LogoLoader> with TickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  late final _bar = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _spin.dispose();
    _breath.dispose();
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0B4A2F),
      body: Band(
        full: true,
        child: SizedBox.expand(
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(),
                SizedBox(
                  width: 176,
                  height: 176,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      RotationTransition(turns: _spin, child: const CustomPaint(size: Size(176, 176), painter: _RingPainter())),
                      ScaleTransition(
                        scale: Tween(begin: 1.0, end: 1.06).animate(CurvedAnimation(parent: _breath, curve: Curves.easeInOut)),
                        child: Image.asset('assets/images/logo-mark.png', width: 124),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const Wordmark(size: 26),
                const SizedBox(height: 10),
                Text(widget.label ?? '${app.t('common.securing')}…', style: const TextStyle(color: Color(0xFFCFE6D8), fontSize: 14)),
                const SizedBox(height: 22),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    width: 160,
                    height: 4,
                    child: Stack(children: [
                      Container(color: Colors.white.withValues(alpha: .1)),
                      AnimatedBuilder(
                        animation: _bar,
                        builder: (_, __) => FractionalTranslation(
                          translation: Offset(-1 + 3.5 * _bar.value, 0),
                          child: FractionallySizedBox(widthFactor: .4, child: Container(color: const Color(0xFFB8E94A))),
                        ),
                      ),
                    ]),
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.shield_outlined, size: 15, color: Color(0xFFB8E94A)),
                    const SizedBox(width: 6),
                    Text(app.t('common.secureFooter'), style: const TextStyle(color: Color(0xFFCFE6D8), fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 6;
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = Colors.white.withValues(alpha: .1)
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LangSwitch extends StatelessWidget {
  const LangSwitch({super.key, this.dark = true});
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: dark ? Colors.white.withValues(alpha: .1) : c.field, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in ['en', 'fr'])
            GestureDetector(
              onTap: () => app.setLocale(l),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 32,
                constraints: const BoxConstraints(minWidth: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: app.locale == l ? (dark ? const Color(0xFFB8E94A) : c.forest) : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  l.toUpperCase(),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: app.locale == l ? (dark ? const Color(0xFF0B4A2F) : Colors.white) : (dark ? Colors.white70 : c.muted),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ThemeButton extends StatelessWidget {
  const ThemeButton({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final dark = MW.of(context).dark;
    return GlassIconButton(
      icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      tooltip: dark ? app.t('profile.themeLight') : app.t('profile.themeDark'),
      onPressed: () => app.toggleTheme(dark),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.onPressed, this.tooltip, this.size = 42});
  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final double size;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip ?? '',
        child: Material(
          color: Colors.white.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onPressed,
            child: SizedBox(width: size, height: size, child: Icon(icon, color: Colors.white, size: 20)),
          ),
        ),
      );
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    final url = Api.fixUrl(user?.avatarUrl);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: const Color(0xFFB8E94A), borderRadius: BorderRadius.circular(size * .3)),
      child: Text(Fmt.initials(user?.firstName, user?.lastName), style: display(size: size * .32, color: const Color(0xFF0B4A2F))),
    );
    if (url == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .3),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        headers: const {'ngrok-skip-browser-warning': '1'},
        // In a browser, fall back to an <img> tag when the API serves the photo without CORS headers.
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

// ---------------------------------------------------------------- Page header

/// Dark band at the top of each screen: back button, title, optional action and content.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.back = false, this.onBack, this.action, this.child});
  final String title;
  final String? subtitle;
  final bool back;
  final VoidCallback? onBack;
  final Widget? action;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final top = MediaQuery.of(context).padding.top;
    return Band(
      padding: EdgeInsets.fromLTRB(20, top + 14, 20, 22),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (back || onBack != null) ...[
                  GlassIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: app.t('common.back'),
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: display(size: 22, color: Colors.white)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: const TextStyle(fontSize: 13.5, color: Color(0xFFCFE6D8))),
                      ],
                    ],
                  ),
                ),
                if (action != null) ...[const SizedBox(width: 10), action!],
              ],
            ),
            if (child != null) ...[const SizedBox(height: 18), child!],
          ],
        ),
      ),
    );
  }
}

/// Screen skeleton: header band + scrolling padded body with pull-to-refresh.
class PageScaffold extends StatelessWidget {
  const PageScaffold({super.key, required this.header, required this.children, this.onRefresh, this.bottom, this.padding});
  final Widget header;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final Widget? bottom;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: EdgeInsets.zero,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      children: [
        header,
        Padding(
          padding: padding ?? const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _gap(children, 20)),
        ),
      ],
    );
    return Scaffold(
      body: Stack(
        children: [
          const _Watermark(),
          onRefresh == null ? list : RefreshIndicator(color: MW.of(context).brand, onRefresh: onRefresh!, child: list),
        ],
      ),
      bottomNavigationBar: bottom,
    );
  }
}

List<Widget> _gap(List<Widget> items, double g) {
  final out = <Widget>[];
  for (final w in items) {
    if (out.isNotEmpty) out.add(SizedBox(height: g));
    out.add(w);
  }
  return out;
}

class _Watermark extends StatelessWidget {
  const _Watermark();
  @override
  Widget build(BuildContext context) {
    if (MW.of(context).dark) return const SizedBox.shrink();
    return Positioned(
      right: -120,
      bottom: 40,
      child: IgnorePointer(child: Image.asset('assets/images/watermark-dark.png', width: 460)),
    );
  }
}

// ---------------------------------------------------------------- Buttons

enum BtnKind { primary, secondary, gold, ghost, danger, glass }

class Btn extends StatelessWidget {
  const Btn(
      {super.key,
      required this.label,
      this.onPressed,
      this.kind = BtnKind.primary,
      this.icon,
      this.loading = false,
      this.height = 54,
      this.expand = true,
      this.needsNetwork = false});
  final bool needsNetwork;
  final String label;
  final VoidCallback? onPressed;
  final BtnKind kind;
  final IconData? icon;
  final bool loading;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    // Payments and changes need the server: offline, the button says so and is disabled.
    if (needsNetwork && AppScope.of(context).offline) {
      return Btn(label: AppScope.of(context).t('offline.required'), kind: kind, icon: Icons.cloud_off_rounded, height: height, expand: expand);
    }
    final c = MW.of(context);
    final (bg, fg, border) = switch (kind) {
      BtnKind.primary => (c.brand, Colors.white, null),
      BtnKind.secondary => (c.surface, c.ink, c.line),
      BtnKind.gold => (c.gold, const Color(0xFF0B4A2F), null),
      BtnKind.ghost => (Colors.transparent, c.brand, null),
      BtnKind.danger => (c.dangerSoft, c.danger, null),
      BtnKind.glass => (Colors.white.withValues(alpha: .12), Colors.white, null),
    };
    final disabled = onPressed == null || loading;
    final child = loading
        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 19, color: fg), const SizedBox(width: 8)],
              Flexible(
                  child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: fg))),
            ],
          );
    final btn = AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: onPressed == null ? .45 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: border == null ? BorderSide.none : BorderSide(color: border, width: 1.2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: disabled ? null : onPressed,
          child: Container(height: height, padding: const EdgeInsets.symmetric(horizontal: 18), alignment: Alignment.center, child: child),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class LinkText extends StatelessWidget {
  const LinkText(this.text, {super.key, required this.onTap, this.color, this.size = 14});
  final String text;
  final VoidCallback? onTap;
  final Color? color;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Text(text,
            style:
                TextStyle(fontSize: size, fontWeight: onTap == null ? FontWeight.w500 : FontWeight.w600, color: onTap == null ? c.muted : (color ?? c.brand))),
      ),
    );
  }
}

// ---------------------------------------------------------------- Surfaces

class MWCard extends StatelessWidget {
  const MWCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.color});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Material(
      color: color ?? c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: c.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.child, this.last = false});
  final String label;
  final Widget child;
  final bool last;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.line))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(label, style: TextStyle(fontSize: 14, color: c.muted))),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child:
                  DefaultTextStyle.merge(textAlign: TextAlign.right, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.ink), child: child),
            ),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(title, style: display(size: 18, color: MW.of(context).ink))),
          if (action != null) LinkText(action!, onTap: onAction),
        ],
      );
}

enum AlertKind { error, info, warning, success }

class AlertBox extends StatelessWidget {
  const AlertBox(this.text, {super.key, this.kind = AlertKind.error, this.icon});
  final String text;
  final AlertKind kind;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final (bg, fg, ic) = switch (kind) {
      AlertKind.error => (c.dangerSoft, c.danger, Icons.error_outline_rounded),
      AlertKind.info => (c.infoSoft, c.info, Icons.info_outline_rounded),
      AlertKind.warning => (c.goldSoft, c.goldInk, Icons.warning_amber_rounded),
      AlertKind.success => (c.brandSoft, c.brand, Icons.check_circle_outline_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? ic, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w500, color: fg))),
        ],
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final app = AppScope.of(context);
    final (bg, fg) = switch (status) {
      'successful' => (c.brandSoft, c.brand),
      'failed' || 'refund_failed' => (c.dangerSoft, c.danger),
      'expired' => (c.field, c.muted),
      'refunded' || 'refund_pending' => (c.infoSoft, c.info),
      _ => (c.goldSoft, c.goldInk),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(app.t('status.$status'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.text, this.action});
  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: c.line)),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(20)),
            child: Icon(icon, color: c.brand, size: 28),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: display(size: 17, color: c.ink)),
          if (text != null) ...[
            const SizedBox(height: 6),
            Text(text!, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.muted, height: 1.45)),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (error is ApiError && (error as ApiError).code == 'NETWORK') return OopsView(compact: true, onRetry: onRetry);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AlertBox(app.i18n.errorMessage(error)),
        const SizedBox(height: 12),
        Btn(label: app.t('common.retry'), kind: BtnKind.secondary, icon: Icons.refresh_rounded, onPressed: onRetry),
      ],
    );
  }
}

// ---------------------------------------------------------------- Skeletons

class Skel extends StatefulWidget {
  const Skel({super.key, this.width, this.height = 14, this.radius = 10, this.onDark = false});
  final double? width;
  final double height;
  final double radius;
  final bool onDark;
  @override
  State<Skel> createState() => _SkelState();
}

class _SkelState extends State<Skel> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final base = widget.onDark ? Colors.white.withValues(alpha: .1) : c.field;
    final shine = widget.onDark ? Colors.white.withValues(alpha: .16) : c.surface.withValues(alpha: .7);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-1 + 3 * _c.value - 1, 0),
            end: Alignment(-1 + 3 * _c.value, 0),
            colors: [base, shine, base],
          ),
        ),
      ),
    );
  }
}

class SkelRows extends StatelessWidget {
  const SkelRows({super.key, this.n = 6});
  final int n;
  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < n; i++)
            Opacity(
              opacity: (1 - i * .12).clamp(.2, 1),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Skel(width: 44, height: 44, radius: 16),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FractionallySizedBox(widthFactor: .6, child: Skel(height: 13)),
                      SizedBox(height: 8),
                      FractionallySizedBox(widthFactor: .4, child: Skel(height: 11)),
                    ]),
                  ),
                  SizedBox(width: 12),
                  Skel(width: 80, height: 15),
                ]),
              ),
            ),
        ],
      );
}

class SkelForm extends StatelessWidget {
  const SkelForm({super.key});
  @override
  Widget build(BuildContext context) => MWCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < 3; i++) ...[
            const Skel(width: 110, height: 12),
            const SizedBox(height: 8),
            Skel(height: i == 1 ? 64 : 52, radius: 16),
            const SizedBox(height: 18),
          ],
          const Skel(height: 52, radius: 16),
        ]),
      );
}

class SkelCards extends StatelessWidget {
  const SkelCards({super.key, this.n = 4});
  final int n;
  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: .95,
        children: [
          for (var i = 0; i < n; i++)
            MWCard(
              padding: const EdgeInsets.all(16),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Skel(width: 60, height: 11),
                SizedBox(height: 12),
                Skel(height: 14),
                SizedBox(height: 12),
                Skel(width: 90, height: 20),
                Spacer(),
                Skel(height: 6, radius: 6),
              ]),
            ),
        ],
      );
}

class SkelDetail extends StatelessWidget {
  const SkelDetail({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        const SizedBox(height: 10),
        const Skel(width: 84, height: 84, radius: 42),
        const SizedBox(height: 14),
        const Skel(width: 190, height: 18),
        const SizedBox(height: 10),
        const Skel(width: 240, height: 13),
        const SizedBox(height: 24),
        MWCard(
          child: Column(children: [
            for (var i = 0; i < 5; i++)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 9),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Skel(width: 90, height: 12), Skel(width: 120, height: 12)]),
              ),
          ]),
        ),
      ]);
}

// ---------------------------------------------------------------- Inputs

class MWTextField extends StatelessWidget {
  const MWTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.keyboardType,
    this.maxLength,
    this.onChanged,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final TextInputType? keyboardType;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    OutlineInputBorder b(Color col) => OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: col, width: 1.6));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLength: maxLength,
          onChanged: onChanged,
          autofillHints: autofillHints,
          textCapitalization: textCapitalization,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.ink),
          cursorColor: c.brand,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.muted.withValues(alpha: .6), fontWeight: FontWeight.w500),
            counterText: '',
            filled: true,
            fillColor: c.field,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
            enabledBorder: b(error != null ? c.danger : Colors.transparent),
            focusedBorder: b(error != null ? c.danger : c.brand),
            border: b(Colors.transparent),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error!, style: TextStyle(fontSize: 12.5, color: c.danger, fontWeight: FontWeight.w500)),
        ],
      ],
    );
  }
}

/// Tappable field that opens the date picker. Value is an ISO date (yyyy-MM-dd) or ''.
class DateField extends StatelessWidget {
  const DateField(
      {super.key, required this.label, required this.value, required this.onChanged, this.first, this.last, this.hint, this.error, this.compact = false});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final DateTime? first;
  final DateTime? last;
  final String? hint;
  final String? error;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final app = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
        const SizedBox(height: 6),
        Material(
          color: c.field,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16), side: BorderSide(color: error != null ? c.danger : Colors.transparent, width: 1.6)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              FocusManager.instance.primaryFocus?.unfocus();
              final f = first ?? DateTime(1920);
              final l = last ?? DateTime(2100);
              var initial = DateTime.tryParse(value) ?? DateTime.now();
              if (initial.isBefore(f)) initial = f;
              if (initial.isAfter(l)) initial = l;
              final d = await showDatePicker(
                context: context,
                initialDate: initial,
                firstDate: f,
                lastDate: l,
                locale: Locale(app.locale),
                helpText: app.t('mobile.pickDate'),
              );
              if (d != null) onChanged(Fmt.isoDate(d));
            },
            child: Container(
              height: compact ? 48 : 54,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                Expanded(
                  child: Text(
                    value.isEmpty ? '—' : Fmt.date(value, app.locale),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: compact ? 14 : 16, fontWeight: FontWeight.w600, color: value.isEmpty ? c.muted : c.ink),
                  ),
                ),
                Icon(Icons.calendar_today_outlined, size: 18, color: c.muted),
              ]),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error!, style: TextStyle(fontSize: 12.5, color: c.danger)),
        ] else if (hint != null) ...[
          const SizedBox(height: 6),
          Text(hint!, style: TextStyle(fontSize: 12.5, color: c.muted)),
        ],
      ],
    );
  }
}

class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.value, required this.options, required this.onChanged});
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: v == value ? c.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: v == value ? [BoxShadow(color: Colors.black.withValues(alpha: .08), blurRadius: 8, offset: const Offset(0, 2))] : null,
                  ),
                  child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: v == value ? c.brand : c.muted)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class Chip2 extends StatelessWidget {
  const Chip2({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    return Material(
      color: selected ? (c.dark ? c.brand : c.forest) : c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: BorderSide(color: selected ? Colors.transparent : c.line)),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: selected ? Colors.white : c.ink)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Sheets

/// Bottom sheet with a title (the web app's Modal).
Future<T?> showSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: MW.of(context).surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) {
      final c = MW.of(ctx);
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.of(ctx).padding.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text(title, style: display(size: 19, color: c.ink))),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: Icon(Icons.close_rounded, color: c.muted),
                  tooltip: AppScope.of(ctx).t('common.close'),
                ),
              ]),
              const SizedBox(height: 12),
              builder(ctx),
            ],
          ),
        ),
      );
    },
  );
}

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Shakes its child when [trigger] changes (wrong code).
class Shake extends StatefulWidget {
  const Shake({super.key, required this.trigger, required this.child});
  final int trigger;
  final Widget child;
  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final v = _c.value;
          final dx = v == 0 || v == 1 ? 0.0 : 8 * (1 - v) * (((v * 10).floor().isEven) ? 1 : -1);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: widget.child,
      );
}

/// Fades and lifts content in when it first appears.
class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 6 * (1 - v)), child: child)),
        child: child,
      );
}
