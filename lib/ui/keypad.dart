import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format.dart';
import '../core/scope.dart';
import 'theme.dart';

/// In-app numeric keypad (same idea as the web app's Keypad.tsx): number fields never open
/// the phone's keyboard; this secure keypad slides up from the bottom instead.

const double kKeypadHeight = 292;
const _tapGroup = 'mw-keypad';

class KeypadTarget {
  KeypadTarget({required this.get, required this.apply, required this.max, this.label, required this.context});
  final String Function() get;
  final void Function(String) apply;
  final int max;
  final String? label;
  final BuildContext context;
}

class KeypadController extends ValueNotifier<KeypadTarget?> {
  KeypadController._() : super(null);
  static final instance = KeypadController._();

  void open(KeypadTarget t) => value = t;
  void close([KeypadTarget? t]) {
    if (t == null || value == t) value = null;
  }
}

/// Put once above the navigator (MaterialApp.builder). Shows the keypad and makes room for it.
class KeypadHost extends StatelessWidget {
  const KeypadHost({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KeypadTarget?>(
      valueListenable: KeypadController.instance,
      builder: (context, target, _) {
        final mq = MediaQuery.of(context);
        final open = target != null;
        return ColoredBox(
          color: MW.of(context).surface,
          child: Stack(
            children: [
              MediaQuery(
                // Scaffolds shrink as if a keyboard were open, so the field stays visible.
                data: open ? mq.copyWith(viewInsets: mq.viewInsets.copyWith(bottom: kKeypadHeight + mq.padding.bottom)) : mq,
                child: child,
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: 0,
                right: 0,
                bottom: open ? 0 : -(kKeypadHeight + mq.padding.bottom + 20),
                child: TapRegion(
                  groupId: _tapGroup,
                  child: _KeypadSheet(target: target),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _KeypadSheet extends StatelessWidget {
  const _KeypadSheet({required this.target});
  final KeypadTarget? target;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;
    return Material(
      color: const Color(0xFF0B4A2F),
      elevation: 24,
      shadowColor: Colors.black,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      child: SizedBox(
        height: kKeypadHeight + bottom,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 10, 12, bottom + 10),
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: 6),
                  const Icon(Icons.shield_outlined, size: 15, color: Color(0xFFB8E94A)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      target?.label ?? app.t('keypad.secure'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFFCFE6D8), fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                  SizedBox(
                    height: 32,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFB8E94A),
                        foregroundColor: const Color(0xFF0B4A2F),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        textStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      onPressed: () => KeypadController.instance.close(),
                      child: Text(app.t('keypad.done')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              KeypadGrid(
                dark: true,
                onKey: (k) {
                  final t = target;
                  if (t == null) return;
                  final cur = t.get();
                  if (k == 'del') {
                    if (cur.isNotEmpty) t.apply(cur.substring(0, cur.length - 1));
                    return;
                  }
                  if (cur.length >= t.max) return;
                  t.apply(cur + k);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The 12 keys. Used by the sliding keypad and inline under PIN / OTP boxes.
class KeypadGrid extends StatefulWidget {
  const KeypadGrid({super.key, required this.onKey, this.dark = false, this.keyHeight = 52});
  final void Function(String key) onKey;
  final bool dark;
  final double keyHeight;

  @override
  State<KeypadGrid> createState() => _KeypadGridState();
}

class _KeypadGridState extends State<KeypadGrid> {
  Timer? _repeat;

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  void _press(String k) {
    HapticFeedback.selectionClick();
    widget.onKey(k);
  }

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', 'del'];
    final keyBg = widget.dark ? Colors.white.withValues(alpha: .09) : c.field;
    final fg = widget.dark ? Colors.white : c.ink;
    final h = widget.keyHeight;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < 4; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var col = 0; col < 3; col++) ...[
                if (col > 0) const SizedBox(width: 8),
                Expanded(child: _key(keys[r * 3 + col], h, keyBg, fg, c)),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _key(String k, double h, Color bg, Color fg, MW c) {
    if (k.isEmpty) return SizedBox(height: h);
    final del = k == 'del';
    return Semantics(
      button: true,
      label: del ? AppScope.of(context).t('keypad.del') : k,
      child: GestureDetector(
        onTapDown: (_) {
          _press(k);
          if (del) {
            _repeat?.cancel();
            _repeat = Timer.periodic(const Duration(milliseconds: 140), (_) {
              if (_repeat!.tick > 3) widget.onKey('del');
            });
          }
        },
        onTapUp: (_) => _repeat?.cancel(),
        onTapCancel: () => _repeat?.cancel(),
        child: _PressScale(
          child: Container(
            height: h,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: del ? Colors.transparent : bg, borderRadius: BorderRadius.circular(16)),
            child: del
                ? Icon(Icons.backspace_outlined, color: widget.dark ? const Color(0xFFCFE6D8) : c.muted, size: 24)
                : Text(k, style: display(size: 24, weight: FontWeight.w600, color: fg)),
          ),
        ),
      ),
    );
  }
}

class _PressScale extends StatefulWidget {
  const _PressScale({required this.child});
  final Widget child;
  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => setState(() => _down = true),
        onPointerUp: (_) => setState(() => _down = false),
        onPointerCancel: (_) => setState(() => _down = false),
        child: AnimatedScale(scale: _down ? .96 : 1, duration: const Duration(milliseconds: 90), child: widget.child),
      );
}

enum NumKind { phone, amount, secret, plain }

/// A digits-only field driven by the in-app keypad (phone +237, amount XAF, secret code, plain number).
class NumField extends StatefulWidget {
  const NumField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.kind = NumKind.plain,
    this.maxLength,
    this.hint,
    this.hintWidget,
    this.error,
    this.autofocus = false,
    this.placeholder,
    this.large = false,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final NumKind kind;
  final int? maxLength;
  final String? hint;
  final Widget? hintWidget;
  final String? error;
  final bool autofocus;
  final String? placeholder;
  final bool large;

  @override
  State<NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<NumField> {
  KeypadTarget? _target;
  late String _value = widget.value;

  int get _max =>
      widget.maxLength ??
      (widget.kind == NumKind.phone
          ? 9
          : widget.kind == NumKind.amount
              ? 9
              : widget.kind == NumKind.secret
                  ? 6
                  : 6);

  @override
  void initState() {
    super.initState();
    KeypadController.instance.addListener(_onKeypad);
    if (widget.autofocus) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _open() : null);
  }

  @override
  void didUpdateWidget(NumField old) {
    super.didUpdateWidget(old);
    _value = widget.value;
  }

  @override
  void dispose() {
    KeypadController.instance.removeListener(_onKeypad);
    final t = _target;
    // Closing notifies listeners: never do it while the tree is being torn down.
    if (t != null && KeypadController.instance.value == t) {
      WidgetsBinding.instance.addPostFrameCallback((_) => KeypadController.instance.close(t));
    }
    super.dispose();
  }

  void _onKeypad() {
    if (mounted) setState(() {});
  }

  bool get _active => _target != null && KeypadController.instance.value == _target;

  void _open() {
    FocusManager.instance.primaryFocus?.unfocus();
    _target = KeypadTarget(
      get: () => _value,
      apply: (v) {
        var next = v.replaceAll(RegExp(r'\D'), '');
        if (widget.kind == NumKind.amount) next = next.replaceFirst(RegExp(r'^0+'), '');
        _value = next;
        widget.onChanged(next);
      },
      max: _max,
      label: widget.label,
      context: context,
    );
    KeypadController.instance.open(_target!);
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted) Scrollable.ensureVisible(context, alignment: .3, duration: const Duration(milliseconds: 220));
    });
  }

  String get _display {
    final v = widget.value;
    switch (widget.kind) {
      case NumKind.phone:
        return Fmt.localPhone(v);
      case NumKind.amount:
        return v.isEmpty ? '' : Fmt.amountOnly(int.parse(v), AppScope.of(context).locale);
      case NumKind.secret:
        return '•' * v.length;
      case NumKind.plain:
        return v;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final active = _active;
    final big = widget.large || widget.kind == NumKind.amount;
    final err = widget.error != null;
    final text = _display;
    final placeholder = widget.placeholder ??
        (widget.kind == NumKind.phone
            ? AppScope.of(context).t('auth.phonePlaceholder')
            : widget.kind == NumKind.amount
                ? '0'
                : '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
        const SizedBox(height: 6),
        TapRegion(
          groupId: _tapGroup,
          onTapOutside: (_) {
            if (_active) KeypadController.instance.close(_target);
          },
          child: GestureDetector(
            onTap: _open,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: big ? 64 : 54,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: c.field,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: err
                        ? c.danger
                        : active
                            ? c.brand
                            : Colors.transparent,
                    width: 1.6),
              ),
              child: Row(
                children: [
                  if (widget.kind == NumKind.phone) ...[
                    Text('+237', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.ink)),
                    Container(width: 1, height: 22, margin: const EdgeInsets.symmetric(horizontal: 12), color: c.line),
                  ],
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            text.isEmpty ? (active ? '' : placeholder) : text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: big
                                ? display(size: 24, color: text.isEmpty ? c.muted.withValues(alpha: .6) : c.ink)
                                : TextStyle(
                                    fontSize: widget.kind == NumKind.secret ? 22 : 16.5,
                                    letterSpacing: widget.kind == NumKind.secret ? 4 : .2,
                                    fontWeight: FontWeight.w600,
                                    color: text.isEmpty ? c.muted.withValues(alpha: .6) : c.ink,
                                  ),
                          ),
                        ),
                        if (active) _Caret(color: c.brand, height: big ? 26 : 20),
                      ],
                    ),
                  ),
                  if (widget.kind == NumKind.amount) Text('XAF', style: display(size: 15, color: c.muted, weight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
        if (err) ...[
          const SizedBox(height: 6),
          Text(widget.error!, style: TextStyle(fontSize: 12.5, color: c.danger, fontWeight: FontWeight.w500)),
        ] else if (widget.hintWidget != null) ...[
          const SizedBox(height: 6),
          DefaultTextStyle.merge(style: TextStyle(fontSize: 12.5, color: c.muted), child: widget.hintWidget!),
        ] else if (widget.hint != null) ...[
          const SizedBox(height: 6),
          Text(widget.hint!, style: TextStyle(fontSize: 12.5, color: c.muted)),
        ],
      ],
    );
  }
}

class _Caret extends StatefulWidget {
  const _Caret({required this.color, required this.height});
  final Color color;
  final double height;
  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _c,
        child: Container(width: 2, height: widget.height, margin: const EdgeInsets.only(left: 2), color: widget.color),
      );
}

/// One box per digit (PIN 4 boxes, SMS code 6 boxes) with an inline keypad below.
class DigitsEntry extends StatefulWidget {
  const DigitsEntry({
    super.key,
    required this.length,
    required this.value,
    required this.onChanged,
    this.onComplete,
    this.secret = false,
    this.error = false,
    this.enabled = true,
  });

  final int length;
  final String value;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onComplete;
  final bool secret;
  final bool error;
  final bool enabled;

  @override
  State<DigitsEntry> createState() => _DigitsEntryState();
}

class _DigitsEntryState extends State<DigitsEntry> {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DigitBoxes(length: widget.length, value: widget.value, secret: widget.secret, error: widget.error),
        const SizedBox(height: 20),
        KeypadGrid(
          onKey: (k) {
            if (!widget.enabled) return;
            final cur = widget.value;
            if (k == 'del') {
              if (cur.isNotEmpty) widget.onChanged(cur.substring(0, cur.length - 1));
              return;
            }
            if (cur.length >= widget.length) return;
            final next = cur + k;
            widget.onChanged(next);
            if (next.length == widget.length) widget.onComplete?.call(next);
          },
        ),
      ],
    );
  }
}

class DigitBoxes extends StatelessWidget {
  const DigitBoxes({super.key, required this.length, required this.value, this.secret = false, this.error = false});
  final int length;
  final String value;
  final bool secret;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final size = length > 4 ? 48.0 : 58.0;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < length; i++) ...[
          if (i > 0) SizedBox(width: length > 4 ? 8 : 12),
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: size,
            height: size + 6,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.field,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: error
                    ? c.danger
                    : i == value.length
                        ? c.brand
                        : i < value.length
                            ? c.brand.withValues(alpha: .35)
                            : Colors.transparent,
                width: 1.6,
              ),
            ),
            child: i < value.length
                ? (secret
                    ? Container(width: 14, height: 14, decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle))
                    : Text(value[i], style: display(size: 24, color: c.ink)))
                : null,
          ),
        ],
      ],
    );
  }
}
