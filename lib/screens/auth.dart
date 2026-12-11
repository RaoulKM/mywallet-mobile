import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/biometric.dart';
import '../core/config.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../ui/keypad.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

Future<void> openLegal(String slug) => launchUrl(Uri.parse('${AppConfig.webUrl}/legal/$slug'), mode: LaunchMode.externalApplication);

/// Dark green band with the logo, then a white sheet holding the form (web AuthLayout, mobile layout).
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.title, this.subtitle, required this.child, this.onBack, this.steps, this.stepIndex = 0});
  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onBack;
  final List<String>? steps;
  final int stepIndex;

  @override
  Widget build(BuildContext context) {
    final c = MW.of(context);
    final app = AppScope.of(context);
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: c.surface,
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Band(
              full: true,
              padding: EdgeInsets.fromLTRB(22, top + 14, 22, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    LogoMark(size: 44),
                    SizedBox(width: 12),
                    Wordmark(size: 20),
                    Spacer(),
                    LangSwitch(),
                  ]),
                  const SizedBox(height: 26),
                  FadeIn(key: ValueKey(title), child: Text(title, style: display(size: 27, color: Colors.white, height: 1.15))),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Text(subtitle!, style: const TextStyle(fontSize: 14.5, color: Color(0xFFCFE6D8), height: 1.4)),
                  ],
                ],
              ),
            ),
            ColoredBox(
              color: c.forest,
              child: Container(
                constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height * .55),
                decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
                padding: EdgeInsets.fromLTRB(20, 24, 20, 28 + MediaQuery.of(context).padding.bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (onBack != null) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Material(
                          color: c.field,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: onBack,
                            child: SizedBox(width: 44, height: 44, child: Icon(Icons.arrow_back_rounded, color: c.ink, semanticLabel: app.t('common.back'))),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (steps != null) ...[
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (var i = 0; i < steps!.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                height: 6,
                                decoration: BoxDecoration(color: i <= stepIndex ? c.brand : c.line, borderRadius: BorderRadius.circular(6)),
                              ),
                              const SizedBox(height: 6),
                              Text(steps![i], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: i == stepIndex ? c.brand : c.muted)),
                            ]),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 22),
                    ],
                    FadeIn(key: ValueKey('$title$stepIndex'), child: child),
                    const SizedBox(height: 28),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.shield_outlined, size: 14, color: c.gold),
                      const SizedBox(width: 6),
                      Flexible(child: Text(app.t('common.secureFooter'), style: TextStyle(fontSize: 12, color: c.muted))),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Login

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String phone = '';
  String pin = '';
  String error = '';
  bool loading = false;
  bool entering = false;
  Map<String, dynamic>? bio;

  /// Returning user on this device: only the secret code is asked (v2 mockup).
  bool get returning => !changed && (AppScope.read(context).lastPhone ?? '').length == 12;
  bool changed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final last = AppScope.read(context).lastPhone ?? '';
      if (mounted && phone.isEmpty && last.length == 12) setState(() => phone = last.substring(3));
    });
    Biometric.instance.enrolment().then((e) async {
      if (e == null || !await Biometric.instance.available() || !mounted) return;
      setState(() {
        bio = e;
        final p = '${e['phone'] ?? ''}';
        if (phone.isEmpty && p.length == 12) phone = p.substring(3);
      });
      // Open the fingerprint prompt straight away (the code stays available below).
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (mounted && !AppScope.read(context).sessionExpired) fingerprint();
    });
  }

  Future<void> fingerprint() async {
    final app = AppScope.read(context);
    if (loading) return;
    KeypadController.instance.close();
    setState(() {
      error = '';
      loading = true;
    });
    try {
      final res = await Biometric.instance.login(app.t('bio.loginReason'));
      setState(() => entering = true);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await app.signIn(res['token'] as String, User((res['user'] as Map).cast<String, dynamic>()));
    } catch (e) {
      if (!mounted) return;
      final cancelled = e is ApiError && e.code == 'CANCELLED';
      setState(() {
        if (!cancelled) error = app.i18n.errorMessage(e);
        if (e is ApiError && e.code == 'BIOMETRIC_INVALID') bio = null;
        loading = false;
        entering = false;
      });
    }
  }

  Future<void> submit() async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    setState(() => error = '');
    if (phone.length != 9) return setState(() => error = app.t('errors.INVALID_PHONE'));
    if (pin.length < 4) return setState(() => error = app.t('auth.pinTooShort'));
    setState(() => loading = true);
    try {
      final res = await Api.instance.post('/auth/login', {'phone': Fmt.toMsisdn(phone), 'pin': pin, 'device_name': Biometric.deviceName});
      setState(() => entering = true);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await app.signIn(res['token'] as String, User((res['user'] as Map).cast<String, dynamic>()));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = app.i18n.errorMessage(e);
        pin = '';
        loading = false;
        entering = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (entering) return const LogoLoader();
    if (returning) return _returning(app);
    return AuthLayout(
      title: app.t('auth.welcomeBack'),
      subtitle: app.t('auth.loginSubtitle'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (app.sessionExpired) ...[AlertBox(app.t('common.sessionExpired'), kind: AlertKind.info), const SizedBox(height: 16)],
        if (bio != null) ...[
          _FingerprintButton(phone: Fmt.phone('${bio!['phone']}'), onTap: loading ? null : fingerprint),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Divider(color: MW.of(context).line)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(app.t('bio.or'), style: TextStyle(fontSize: 12.5, color: MW.of(context).muted)),
            ),
            Expanded(child: Divider(color: MW.of(context).line)),
          ]),
          const SizedBox(height: 14),
        ],
        NumField(label: app.t('auth.phone'), kind: NumKind.phone, value: phone, onChanged: (v) => setState(() => phone = v)),
        const SizedBox(height: 16),
        NumField(label: app.t('auth.pin'), kind: NumKind.secret, maxLength: 6, value: pin, onChanged: (v) => setState(() => pin = v)),
        Align(
          alignment: Alignment.centerRight,
          child: LinkText(app.t('auth.forgotPin'), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ForgotPinScreen()))),
        ),
        if (error.isNotEmpty) ...[const SizedBox(height: 6), AlertBox(error)],
        const SizedBox(height: 14),
        Btn(label: app.t('auth.login'), loading: loading, onPressed: submit),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(app.t('auth.noAccount'), style: TextStyle(color: MW.of(context).muted, fontSize: 14)),
          LinkText(app.t('auth.createAccount'), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignupScreen()))),
        ]),
      ]),
    );
  }

  /// "Bon retour, Raoul": logo tile, number + Change, then a card with the secret code.
  Widget _returning(dynamic app) {
    final c = MW.of(context);
    final top = MediaQuery.of(context).padding.top;
    final name = app.lastName as String?;
    return Scaffold(
      backgroundColor: c.ground,
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Band(
            full: true,
            padding: EdgeInsets.fromLTRB(22, top + 14, 22, 70),
            child: Column(children: [
              const Align(alignment: Alignment.centerRight, child: LangSwitch()),
              const SizedBox(height: 6),
              Container(
                width: 76,
                height: 76,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10))],
                ),
                child: Image.asset('assets/images/logo-mark.png', fit: BoxFit.contain),
              ),
              const SizedBox(height: 16),
              FadeIn(
                child: Text(
                  name == null || name.isEmpty ? app.t('auth.welcomeBack') : '${app.t('auth.welcomeBack')}, $name',
                  textAlign: TextAlign.center,
                  style: display(size: 22, color: Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(Fmt.phone(Fmt.toMsisdn(phone)), style: const TextStyle(fontSize: 13.5, color: Color(0xFFCFE6D8))),
                const Text('  ·  ', style: TextStyle(fontSize: 13.5, color: Color(0xFFCFE6D8))),
                GestureDetector(
                  onTap: () => setState(() {
                    changed = true;
                    phone = '';
                    pin = '';
                    error = '';
                  }),
                  child: Text(app.t('mobile.change'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFFB8E94A))),
                ),
              ]),
            ]),
          ),
          Transform.translate(
            offset: const Offset(0, -44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: MWCard(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (app.sessionExpired) ...[AlertBox(app.t('common.sessionExpired'), kind: AlertKind.info), const SizedBox(height: 14)],
                  Text(app.t('mobile.enterPin'), textAlign: TextAlign.center, style: display(size: 15, color: c.ink)),
                  const SizedBox(height: 14),
                  NumField(label: app.t('auth.pin'), kind: NumKind.secret, maxLength: 6, value: pin, onChanged: (v) => setState(() => pin = v)),
                  if (error.isNotEmpty) ...[const SizedBox(height: 10), AlertBox(error)],
                  const SizedBox(height: 14),
                  Btn(label: app.t('auth.login'), loading: loading, onPressed: submit),
                  const SizedBox(height: 10),
                  Row(children: [
                    LinkText(app.t('auth.forgotPin'), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ForgotPinScreen()))),
                    const Spacer(),
                    if (bio != null)
                      TextButton.icon(
                        onPressed: loading ? null : fingerprint,
                        icon: Icon(Icons.fingerprint_rounded, size: 20, color: c.brand),
                        label: Text(app.t('mobile.fingerprint'), style: TextStyle(fontWeight: FontWeight.w600, color: c.brand)),
                      ),
                  ]),
                ]),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.shield_outlined, size: 14, color: c.gold),
            const SizedBox(width: 6),
            Flexible(child: Text(app.t('common.secureFooter'), style: TextStyle(fontSize: 12, color: c.muted))),
          ]),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- OTP step

class OtpStep extends StatefulWidget {
  const OtpStep({super.key, required this.msisdn, required this.purpose, this.devCode, required this.onVerified});
  final String msisdn;
  final String purpose;
  final String? devCode;
  final ValueChanged<String> onVerified;
  @override
  State<OtpStep> createState() => _OtpStepState();
}

class _OtpStepState extends State<OtpStep> {
  String code = '';
  String error = '';
  bool loading = false;
  int cooldown = 60;
  late String? devCode = widget.devCode;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  void _tick() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => cooldown--);
      if (cooldown <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> verify(String value) async {
    if (value.length != 6 || loading) return;
    final app = AppScope.read(context);
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final res = await Api.instance.post('/auth/otp/verify', {'phone': widget.msisdn, 'purpose': widget.purpose, 'code': value});
      widget.onVerified(res['verification_token'] as String);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = app.i18n.errorMessage(e);
          code = '';
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> resend() async {
    final app = AppScope.read(context);
    setState(() => error = '');
    try {
      final res = await Api.instance.post('/auth/otp/request', {'phone': widget.msisdn, 'purpose': widget.purpose});
      setState(() {
        devCode = res['dev_code'] as String?;
        cooldown = 60;
      });
      _tick();
    } catch (e) {
      setState(() => error = app.i18n.errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(app.t('auth.otpSubtitle', {'phone': Fmt.phone(widget.msisdn)}), style: TextStyle(fontSize: 15, color: c.muted, height: 1.4)),
      const SizedBox(height: 18),
      DigitsEntry(length: 6, value: code, error: error.isNotEmpty, enabled: !loading, onChanged: (v) => setState(() => code = v), onComplete: verify),
      if (devCode != null) ...[
        const SizedBox(height: 14),
        AlertBox(app.t('auth.otpDev', {'code': devCode}), kind: AlertKind.warning)
      ],
      if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
      const SizedBox(height: 16),
      Btn(label: app.t('auth.verify'), loading: loading, onPressed: code.length == 6 ? () => verify(code) : null),
      const SizedBox(height: 6),
      Center(
        child: LinkText(
          cooldown > 0 ? app.t('auth.otpResendIn', {'s': cooldown}) : app.t('auth.otpResend'),
          onTap: cooldown > 0 ? null : resend,
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- New PIN step

/// Choose then confirm a 4-digit secret code.
class NewPinStep extends StatefulWidget {
  const NewPinStep({super.key, required this.onDone, this.loading = false, this.serverError = ''});
  final ValueChanged<String> onDone;
  final bool loading;
  final String serverError;
  @override
  State<NewPinStep> createState() => _NewPinStepState();
}

class _NewPinStepState extends State<NewPinStep> {
  String pin = '';
  String confirm = '';
  bool confirming = false;
  String error = '';
  int shake = 0;

  void finish(String value) {
    final app = AppScope.read(context);
    if (value != pin) {
      setState(() {
        error = app.t('auth.pinMismatch');
        confirm = '';
        shake++;
      });
      return;
    }
    setState(() => error = '');
    widget.onDone(pin);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final err = error.isNotEmpty ? error : widget.serverError;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(confirming ? app.t('auth.pinConfirmTitle') : app.t('auth.pinTitle'), style: display(size: 18, color: c.ink)),
      const SizedBox(height: 4),
      Text(confirming ? app.t('auth.pinConfirmSubtitle') : app.t('auth.pinSubtitle'), style: TextStyle(fontSize: 14, color: c.muted)),
      const SizedBox(height: 18),
      Shake(
        trigger: shake,
        child: DigitsEntry(
          key: ValueKey(confirming),
          length: 4,
          secret: true,
          value: confirming ? confirm : pin,
          error: error.isNotEmpty,
          enabled: !widget.loading,
          onChanged: (v) => setState(() {
            if (confirming) {
              confirm = v;
            } else {
              pin = v;
            }
            error = '';
          }),
          onComplete: (v) {
            if (confirming) {
              finish(v);
            } else {
              Future.delayed(const Duration(milliseconds: 180), () => mounted ? setState(() => confirming = true) : null);
            }
          },
        ),
      ),
      if (err.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(err)],
      const SizedBox(height: 16),
      if (confirming) ...[
        Btn(label: app.t('common.confirm'), loading: widget.loading, onPressed: confirm.length == 4 ? () => finish(confirm) : null),
        const SizedBox(height: 4),
        Btn(
          label: app.t('common.back'),
          kind: BtnKind.ghost,
          onPressed: () => setState(() {
            confirming = false;
            pin = '';
            confirm = '';
            error = '';
          }),
        ),
      ] else
        Btn(label: app.t('common.continue'), onPressed: pin.length == 4 ? () => setState(() => confirming = true) : null),
    ]);
  }
}

// ---------------------------------------------------------------- Signup

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static const order = ['phone', 'otp', 'identity', 'pin'];
  String step = 'phone';
  bool accepted = false;
  String phone = '';
  String? devCode;
  String token = '';
  final first = TextEditingController();
  final last = TextEditingController();
  final email = TextEditingController();
  final idNumber = TextEditingController();
  String birthDate = '';
  String idType = '';
  Map<String, List<String>> fields = {};
  String error = '';
  bool loading = false;
  String firstName = '';

  String get msisdn => Fmt.toMsisdn(phone);

  @override
  void dispose() {
    for (final c in [first, last, email, idNumber]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> requestCode() async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    setState(() => error = '');
    if (phone.length != 9) return setState(() => error = app.t('errors.INVALID_PHONE'));
    if (!Fmt.isMtn(phone)) return setState(() => error = app.t('errors.OPERATOR_NOT_SUPPORTED'));
    setState(() => loading = true);
    try {
      final res = await Api.instance.post('/auth/otp/request', {'phone': msisdn, 'purpose': 'signup'});
      setState(() {
        devCode = res['dev_code'] as String?;
        step = 'otp';
      });
    } catch (e) {
      setState(() => error = app.i18n.errorMessage(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> register(String pin) async {
    final app = AppScope.read(context);
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final res = await Api.instance.post('/auth/register', {
        'verification_token': token,
        'first_name': first.text.trim(),
        'last_name': last.text.trim(),
        'email': email.text.trim().isEmpty ? null : email.text.trim(),
        'birth_date': birthDate,
        'id_document_type': idType.isEmpty ? null : idType,
        'id_document_number': idNumber.text.trim().isEmpty ? null : idNumber.text.trim(),
        'pin': pin,
        'pin_confirmation': pin,
        'device_name': 'mobile',
        'locale': app.locale,
      });
      final user = User((res['user'] as Map).cast<String, dynamic>());
      firstName = user.firstName;
      setState(() => step = 'done');
      await app.signIn(res['token'] as String, user);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ApiError && e.fields.isNotEmpty && !e.fields.containsKey('pin')) {
          fields = e.fields;
          step = 'identity';
        }
        if (e is ApiError && e.code == 'VERIFICATION_EXPIRED') step = 'phone';
        error = app.i18n.errorMessage(e);
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String? fe(String k) => fields[k]?.isNotEmpty == true ? fields[k]!.first : null;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    if (step == 'done') {
      return AuthLayout(
        title: app.t('auth.welcomeTitle', {'name': firstName}),
        subtitle: app.t('auth.welcomeSubtitle'),
        child: Column(children: [
          const SizedBox(height: 10),
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(32)),
            child: Icon(Icons.check_rounded, size: 46, color: c.brand),
          ),
          const SizedBox(height: 26),
          Btn(label: app.t('auth.start'), onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst)),
        ]),
      );
    }

    final title = switch (step) {
      'phone' => app.t('auth.signupTitle'),
      'otp' => app.t('auth.otpTitle'),
      'identity' => app.t('auth.identityTitle'),
      _ => app.t('auth.pinTitle'),
    };
    final subtitle = step == 'phone'
        ? app.t('auth.signupSubtitle')
        : step == 'identity'
            ? app.t('auth.identitySubtitle')
            : null;

    return PopScope(
      canPop: step == 'phone',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => step = step == 'pin' ? 'identity' : 'phone');
      },
      child: AuthLayout(
        title: title,
        subtitle: subtitle,
        steps: [app.t('auth.stepPhone'), app.t('auth.stepCode'), app.t('auth.stepIdentity'), app.t('auth.stepPin')],
        stepIndex: order.indexOf(step),
        onBack: () => step == 'phone' ? Navigator.of(context).pop() : setState(() => step = step == 'pin' ? 'identity' : 'phone'),
        child: switch (step) {
          'phone' => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              NumField(label: app.t('auth.phone'), kind: NumKind.phone, value: phone, autofocus: true, onChanged: (v) => setState(() => phone = v)),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => accepted = !accepted),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 10, 14, 10),
                  decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(16)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Checkbox(value: accepted, onChanged: (v) => setState(() => accepted = v ?? false)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                          Text('${app.t('auth.accept1')} ', style: const TextStyle(fontSize: 13.5)),
                          GestureDetector(
                            onTap: () => openLegal('cgu'),
                            child: Text(app.t('auth.acceptTerms'),
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.brand, decoration: TextDecoration.underline)),
                          ),
                          Text('${app.t('auth.accept2')} ', style: const TextStyle(fontSize: 13.5)),
                          GestureDetector(
                            onTap: () => openLegal('confidentialite'),
                            child: Text(app.t('auth.acceptPrivacy'),
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.brand, decoration: TextDecoration.underline)),
                          ),
                          const Text('.', style: TextStyle(fontSize: 13.5)),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
              if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
              const SizedBox(height: 16),
              Btn(label: app.t('auth.sendCode'), loading: loading, onPressed: accepted ? requestCode : null),
              const SizedBox(height: 12),
              Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(app.t('auth.haveAccount'), style: TextStyle(color: c.muted, fontSize: 14)),
                LinkText(app.t('auth.login'), onTap: () => Navigator.of(context).pop()),
              ]),
            ]),
          'otp' => OtpStep(
              msisdn: msisdn,
              purpose: 'signup',
              devCode: devCode,
              onVerified: (tok) => setState(() {
                token = tok;
                error = '';
                step = 'identity';
              }),
            ),
          'identity' => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              MWTextField(
                  label: app.t('auth.firstName'),
                  controller: first,
                  error: fe('first_name'),
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.givenName]),
              const SizedBox(height: 14),
              MWTextField(
                  label: app.t('auth.lastName'),
                  controller: last,
                  error: fe('last_name'),
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.familyName]),
              const SizedBox(height: 14),
              MWTextField(
                  label: '${app.t('auth.email')} (${app.t('common.optional')})',
                  controller: email,
                  error: fe('email'),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email]),
              const SizedBox(height: 14),
              DateField(
                label: app.t('auth.birthDate'),
                value: birthDate,
                error: fe('birth_date'),
                first: DateTime(1920),
                last: DateTime.now().subtract(const Duration(days: 365 * 15)),
                onChanged: (v) => setState(() {
                  birthDate = v;
                  fields.remove('birth_date');
                }),
              ),
              const SizedBox(height: 14),
              _IdTypePicker(value: idType, error: fe('id_document_type'), onChanged: (v) => setState(() => idType = v)),
              const SizedBox(height: 14),
              MWTextField(label: app.t('auth.idNumber'), controller: idNumber, error: fe('id_document_number')),
              if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
              const SizedBox(height: 18),
              Btn(
                label: app.t('common.continue'),
                onPressed: () {
                  if (first.text.trim().isEmpty || last.text.trim().isEmpty || birthDate.isEmpty) {
                    setState(() => error = app.t('common.unknownError'));
                    return;
                  }
                  FocusManager.instance.primaryFocus?.unfocus();
                  setState(() {
                    error = '';
                    step = 'pin';
                  });
                },
              ),
            ]),
          _ => NewPinStep(onDone: register, loading: loading, serverError: error),
        },
      ),
    );
  }
}

class _IdTypePicker extends StatelessWidget {
  const _IdTypePicker({required this.value, required this.onChanged, this.error});
  final String value;
  final ValueChanged<String> onChanged;
  final String? error;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${app.t('auth.idType')} (${app.t('common.optional')})', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final k in ['cni', 'passeport', 'carte_sejour'])
          Chip2(label: app.t('auth.idTypes.$k'), selected: value == k, onTap: () => onChanged(value == k ? '' : k)),
      ]),
      if (error != null) ...[const SizedBox(height: 6), Text(error!, style: TextStyle(fontSize: 12.5, color: c.danger))],
    ]);
  }
}

// ---------------------------------------------------------------- Forgot PIN

class ForgotPinScreen extends StatefulWidget {
  const ForgotPinScreen({super.key});
  @override
  State<ForgotPinScreen> createState() => _ForgotPinScreenState();
}

class _ForgotPinScreenState extends State<ForgotPinScreen> {
  static const order = ['phone', 'otp', 'identity', 'pin'];
  String step = 'phone';
  String phone = '';
  String? devCode;
  String token = '';
  String birthDate = '';
  final idNumber = TextEditingController();
  String error = '';
  bool loading = false;

  String get msisdn => Fmt.toMsisdn(phone);

  @override
  void dispose() {
    idNumber.dispose();
    super.dispose();
  }

  Future<void> requestCode() async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    setState(() => error = '');
    if (phone.length != 9) return setState(() => error = app.t('errors.INVALID_PHONE'));
    setState(() => loading = true);
    try {
      final res = await Api.instance.post('/auth/otp/request', {'phone': msisdn, 'purpose': 'pin_reset'});
      setState(() {
        devCode = res['dev_code'] as String?;
        step = 'otp';
      });
    } catch (e) {
      setState(() => error = app.i18n.errorMessage(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> reset(String pin) async {
    final app = AppScope.read(context);
    setState(() {
      loading = true;
      error = '';
    });
    try {
      await Api.instance.post('/auth/pin/reset', {
        'verification_token': token,
        'birth_date': birthDate,
        'id_document_number': idNumber.text.trim().isEmpty ? null : idNumber.text.trim(),
        'pin': pin,
        'pin_confirmation': pin,
      });
      setState(() => step = 'done');
    } catch (e) {
      setState(() {
        if (e is ApiError && e.code == 'IDENTITY_MISMATCH') step = 'identity';
        if (e is ApiError && e.code == 'VERIFICATION_EXPIRED') step = 'phone';
        error = app.i18n.errorMessage(e);
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void back() {
    if (step == 'phone') {
      Navigator.of(context).pop();
    } else {
      setState(() => step = (step == 'otp' || step == 'identity') ? 'phone' : 'identity');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    if (step == 'done') {
      return AuthLayout(
        title: app.t('auth.pinChangedTitle'),
        subtitle: app.t('auth.pinChangedSubtitle'),
        child: Column(children: [
          const SizedBox(height: 10),
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(32)),
            child: Icon(Icons.shield_outlined, size: 44, color: c.brand),
          ),
          const SizedBox(height: 26),
          Btn(label: app.t('auth.backToLogin'), onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst)),
        ]),
      );
    }
    final title = switch (step) {
      'phone' => app.t('auth.forgotTitle'),
      'otp' => app.t('auth.otpTitle'),
      'identity' => app.t('auth.forgotIdentityTitle'),
      _ => app.t('auth.newPinTitle'),
    };
    return PopScope(
      canPop: step == 'phone',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: AuthLayout(
        title: title,
        subtitle: step == 'phone'
            ? app.t('auth.forgotSubtitle')
            : step == 'identity'
                ? app.t('auth.forgotIdentitySubtitle')
                : null,
        steps: [app.t('auth.stepPhone'), app.t('auth.stepCode'), app.t('auth.stepIdentity'), app.t('auth.stepPin')],
        stepIndex: order.indexOf(step),
        onBack: back,
        child: switch (step) {
          'phone' => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              NumField(label: app.t('auth.phone'), kind: NumKind.phone, value: phone, autofocus: true, onChanged: (v) => setState(() => phone = v)),
              if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
              const SizedBox(height: 18),
              Btn(label: app.t('auth.sendCode'), loading: loading, onPressed: requestCode),
            ]),
          'otp' => OtpStep(
              msisdn: msisdn,
              purpose: 'pin_reset',
              devCode: devCode,
              onVerified: (tok) => setState(() {
                token = tok;
                step = 'identity';
              }),
            ),
          'identity' => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              DateField(
                label: app.t('auth.birthDate'),
                value: birthDate,
                first: DateTime(1920),
                last: DateTime.now(),
                onChanged: (v) => setState(() => birthDate = v),
              ),
              const SizedBox(height: 14),
              MWTextField(label: '${app.t('auth.idNumber')} (${app.t('common.optional')})', controller: idNumber),
              if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
              const SizedBox(height: 18),
              Btn(
                label: app.t('common.continue'),
                onPressed: birthDate.isEmpty
                    ? null
                    : () => setState(() {
                          error = '';
                          step = 'pin';
                        }),
              ),
            ]),
          _ => NewPinStep(onDone: reset, loading: loading, serverError: error),
        },
      ),
    );
  }
}

class _FingerprintButton extends StatelessWidget {
  const _FingerprintButton({required this.phone, this.onTap});
  final String phone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    return Material(
      color: c.brandSoft,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.fingerprint_rounded, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.t('bio.login'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                const SizedBox(height: 2),
                Text(app.t('bio.loginAs', {'phone': phone}), style: TextStyle(fontSize: 12.5, color: c.muted)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: c.brand),
          ]),
        ),
      ),
    );
  }
}
