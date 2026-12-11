import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// Animated broken piggy bank, shown when the app cannot reach the server.
class BrokenPiggy extends StatefulWidget {
  const BrokenPiggy({super.key, this.size = 200, this.onDark = false, this.style = 'green'});
  final double size;
  final String style;
  final bool onDark;
  @override
  State<BrokenPiggy> createState() => _BrokenPiggyState();
}

class _BrokenPiggyState extends State<BrokenPiggy> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size * .8,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _PiggyPainter(_c.value, widget.onDark, widget.style)),
      ),
    );
  }
}

class _PiggyPainter extends CustomPainter {
  _PiggyPainter(this.t, this.onDark, this.style);
  final double t;
  final bool onDark;
  final String style;

  // Ceramic green from the app, gold from the logo.
  // Body colours: light, mid, deep, snout face, crack edge (dark, light).
  static const palettes = <String, List<Color>>{
    'green': [Color(0xFF3FBF7F), Color(0xFF2F7D55), Color(0xFF052A1A), Color(0xFF5ED497), Color(0xFF02170D), Color(0xFF1E8A57)],
    'gold': [Color(0xFFFFE9A8), Color(0xFFB8E94A), Color(0xFF8A5E05), Color(0xFFFFF0C2), Color(0xFF5C3E02), Color(0xFFF7D46E)],
    'porcelain': [Color(0xFFFFFFFF), Color(0xFFE6EEE9), Color(0xFF9DB5A8), Color(0xFFFFFFFF), Color(0xFF6E8C7C), Color(0xFFF4F7F5)],
  };
  List<Color> get _p => palettes[style] ?? palettes['green']!;
  Color get _g1 => _p[0];
  Color get _g2 => _p[1];
  Color get _g3 => _p[2];
  static const _gold1 = Color(0xFFFFE08A);
  static const _gold2 = Color(0xFFB8E94A);
  static const _gold3 = Color(0xFF9A6A08);

  // Zigzag crack through the body, top to bottom.
  static const _crack = <Offset>[
    Offset(99, 18),
    Offset(105, 44),
    Offset(95, 62),
    Offset(107, 82),
    Offset(96, 102),
    Offset(103, 122),
    Offset(99, 160),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 200;
    canvas.scale(s, s);
    final wave = math.sin(t * 2 * math.pi);
    final gap = 8 + 2.5 * wave;

    // Soft contact shadow.
    final shadowRect = Rect.fromCenter(center: const Offset(100, 145), width: 168 - wave * 6, height: 18);
    canvas.drawOval(
        shadowRect,
        Paint()
          ..shader = RadialGradient(colors: [Colors.black.withValues(alpha: onDark ? .55 : .28), Colors.black.withValues(alpha: 0)]).createShader(shadowRect));

    Path half(bool left) {
      final p = Path()..moveTo(left ? -20 : 220, -20);
      p.lineTo(_crack.first.dx, -20);
      for (final o in _crack) {
        p.lineTo(o.dx, o.dy);
      }
      p.lineTo(_crack.last.dx, 180);
      p.lineTo(left ? -20 : 220, 180);
      p.close();
      return p;
    }

    for (final left in [true, false]) {
      canvas.save();
      canvas.translate(left ? -gap / 2 : gap / 2, 0);
      canvas.rotate(left ? -.03 - .01 * wave : .025 + .01 * wave);
      canvas.clipPath(half(left));
      _pig(canvas);
      _crackEdge(canvas, left);
      canvas.restore();
    }

    // Coins spilling out, one hopping.
    final hop = (math.sin(t * 2 * math.pi * 2)).abs();
    _coin(canvas, const Offset(74, 142), 9, flat: true);
    _coin(canvas, const Offset(131, 143), 8.5, flat: true);
    _coin(canvas, const Offset(118, 147), 7, flat: true);
    _coin(canvas, Offset(100, 128 - hop * 12), 11);

    // Ceramic shards.
    for (final (o, r, k) in [(const Offset(52, 148), .4, 1.0), (const Offset(152, 149), -.6, .8), (const Offset(88, 152), 1.2, .6)]) {
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.rotate(r);
      canvas.scale(k);
      final shard = Path()..addPolygon(const [Offset(-7, 3), Offset(6, 4), Offset(2, -6), Offset(-3, -4)], true);
      canvas.drawPath(shard, Paint()..shader = LinearGradient(colors: [_g1, _g3]).createShader(const Rect.fromLTWH(-7, -6, 13, 10)));
      canvas.restore();
    }
  }

  void _pig(Canvas canvas) {
    // Legs (behind the body): little ceramic cylinders.
    for (final x in [58.0, 80.0, 122.0, 144.0]) {
      final r = Rect.fromLTWH(x - 9, 104, 18, 28);
      final leg = RRect.fromRectAndRadius(r, const Radius.circular(8));
      canvas.drawRRect(leg, Paint()..shader = LinearGradient(colors: [_g3, _g2, _g1, _g2, _g3], stops: [0, .25, .5, .75, 1]).createShader(r));
      canvas.drawOval(Rect.fromLTWH(x - 9, 127, 18, 6), Paint()..color = _g3);
    }

    // Tail: a curl, lit on one side.
    final tail = Path()
      ..moveTo(34, 74)
      ..cubicTo(20, 66, 14, 86, 25, 86)
      ..cubicTo(34, 86, 28, 72, 15, 77);
    canvas.drawPath(
        tail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(colors: [_g1, _g3]).createShader(const Rect.fromLTWH(12, 64, 24, 24)));

    // Back ear.
    final earBack = Path()
      ..moveTo(112, 44)
      ..quadraticBezierTo(116, 18, 124, 14)
      ..quadraticBezierTo(136, 26, 138, 42)
      ..close();
    canvas.drawPath(earBack, Paint()..color = _g3);

    // Body: glossy ceramic sphere.
    const body = Rect.fromLTWH(28, 30, 144, 98);
    canvas.drawOval(body,
        Paint()..shader = RadialGradient(center: Alignment(-.35, -.55), radius: .95, colors: [_g1, _g2, _g3], stops: [0, .55, 1]).createShader(body));
    // Bounce light from the ground.
    canvas.drawOval(
        body,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.transparent, _g1.withValues(alpha: .25)],
              stops: const [0, .75, 1]).createShader(body));

    // Front ear.
    final ear = Path()
      ..moveTo(122, 42)
      ..quadraticBezierTo(130, 14, 142, 12)
      ..quadraticBezierTo(152, 30, 150, 48)
      ..close();
    canvas.drawPath(
        ear,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_g1, _g2])
              .createShader(const Rect.fromLTWH(122, 12, 30, 36)));
    final inner = Path()
      ..moveTo(130, 40)
      ..quadraticBezierTo(135, 22, 142, 19)
      ..quadraticBezierTo(147, 32, 145, 44)
      ..close();
    canvas.drawPath(inner, Paint()..color = _g3.withValues(alpha: .55));

    // Snout: a short cylinder with a lighter face.
    const snoutSide = Rect.fromLTWH(160, 62, 24, 38);
    canvas.drawRRect(RRect.fromRectAndRadius(snoutSide, const Radius.circular(14)),
        Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_g1, _g2, _g3]).createShader(snoutSide));
    const face = Rect.fromLTWH(172, 62, 16, 38);
    canvas.drawOval(face, Paint()..shader = RadialGradient(center: Alignment(-.3, -.4), colors: [Color(0xFF5ED497), _g2]).createShader(face));
    for (final y in [74.0, 88.0]) {
      final n = Rect.fromCenter(center: Offset(180, y), width: 6, height: 8);
      canvas.drawOval(n, Paint()..color = _g3);
      canvas.drawOval(n.shift(const Offset(.8, 1.2)).deflate(1.6), Paint()..color = Colors.black.withValues(alpha: .5));
    }

    // Closed, sad eye with lashes, and a tear.
    final eye = Paint()
      ..color = const Color(0xFF021A0F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCenter(center: const Offset(146, 62), width: 16, height: 10), .15, math.pi - .3, false, eye);
    for (final a in [.6, 1.2, 1.9]) {
      final o = const Offset(146, 62) + Offset(math.cos(a) * 8, math.sin(a) * 5);
      canvas.drawLine(o, o + Offset(math.cos(a) * 3, math.sin(a) * 3), eye..strokeWidth = 1.6);
    }
    final tear = Path()
      ..moveTo(149, 70)
      ..quadraticBezierTo(154, 80, 149, 82)
      ..quadraticBezierTo(144, 80, 149, 70);
    canvas.drawPath(
        tear, Paint()..shader = const LinearGradient(colors: [Color(0xFFDDF3FF), Color(0xFF6CC3F5)]).createShader(const Rect.fromLTWH(144, 70, 10, 12)));

    // Gold coin slot on the back.
    final slot = RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(84, 36), width: 36, height: 9), const Radius.circular(5));
    canvas.drawRRect(slot, Paint()..shader = const LinearGradient(colors: [_gold1, _gold2, _gold3]).createShader(slot.outerRect));
    canvas.drawRRect(slot.deflate(2.4), Paint()..color = const Color(0xFF010D07));

    // Glossy highlights: a soft sheen and a sharp glint.
    canvas.drawOval(
        const Rect.fromLTWH(46, 40, 62, 26),
        Paint()
          ..color = Colors.white.withValues(alpha: .35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    canvas.drawOval(const Rect.fromLTWH(58, 45, 18, 7), Paint()..color = Colors.white.withValues(alpha: .75));
  }

  // Thickness of the broken ceramic along the crack.
  void _crackEdge(Canvas canvas, bool left) {
    final p = Path()..moveTo(_crack.first.dx, _crack.first.dy);
    for (final o in _crack.skip(1)) {
      p.lineTo(o.dx, o.dy);
    }
    canvas.save();
    canvas.clipPath(Path()..addOval(const Rect.fromLTWH(28, 30, 144, 98)));
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = left ? _p[4] : _p[5]);
    canvas.restore();
  }

  void _coin(Canvas canvas, Offset c, double r, {bool flat = false}) {
    final rect = Rect.fromCenter(center: c, width: r * 2, height: flat ? r * 1.1 : r * 2);
    if (flat) {
      // Edge of a coin lying on the floor.
      canvas.drawOval(rect.shift(const Offset(0, 2.2)), Paint()..color = _gold3);
    } else {
      canvas.drawOval(rect.shift(const Offset(1.5, 1.5)), Paint()..color = _gold3);
    }
    canvas.drawOval(rect,
        Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_gold1, _gold2, _gold3]).createShader(rect));
    canvas.drawOval(
        rect.deflate(r * .22),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = _gold3.withValues(alpha: .7));
    if (!flat) {
      final tp = TextPainter(
        text: TextSpan(text: 'M', style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600, fontSize: r * 1.05, color: _gold3)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      canvas.drawCircle(c + Offset(-r * .45, -r * .45), r * .18, Paint()..color = Colors.white.withValues(alpha: .8));
    }
  }

  @override
  bool shouldRepaint(_PiggyPainter old) => old.t != t || old.onDark != onDark || old.style != style;
}

/// Piggy + "Something went wrong" + retry. Used for network failures.
class OopsView extends StatelessWidget {
  const OopsView({super.key, required this.onRetry, this.onDark = false, this.compact = false, this.extra});
  final VoidCallback onRetry;
  final bool onDark;
  final bool compact;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 8 : 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: BrokenPiggy(size: compact ? 170 : 220, onDark: onDark)),
        const SizedBox(height: 18),
        Text(app.t('oops.title'), textAlign: TextAlign.center, style: display(size: compact ? 20 : 24, color: onDark ? Colors.white : c.ink)),
        const SizedBox(height: 8),
        Text(app.t('oops.text'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.4, color: onDark ? const Color(0xFFCFE6D8) : c.muted)),
        const SizedBox(height: 22),
        Btn(label: app.t('oops.retry'), kind: onDark ? BtnKind.gold : BtnKind.primary, icon: Icons.refresh_rounded, onPressed: onRetry),
        if (extra != null) ...[const SizedBox(height: 8), extra!],
      ]),
    );
  }
}
