import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/biometric.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/scope.dart';
import '../ui/blocks.dart';
import '../ui/keypad.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'auth.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with Loadable<ProfileScreen, List<DeviceSession>> {
  String notice = '';
  String photoError = '';

  @override
  Future<List<DeviceSession>> fetch() async => listOf(await Api.instance.get('/me/sessions')).map(DeviceSession.new).toList();

  Future<void> changePhoto() async {
    final app = AppScope.read(context);
    final source = await showSheet<ImageSource>(
      context,
      title: app.t('profile.changePhoto'),
      builder: (ctx) => Column(children: [
        ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(app.t('mobile.choosePhoto')),
            onTap: () => Navigator.of(ctx).pop(ImageSource.gallery)),
        ListTile(
            leading: const Icon(Icons.photo_camera_outlined), title: Text(app.t('mobile.takePhoto')), onTap: () => Navigator.of(ctx).pop(ImageSource.camera)),
      ]),
    );
    if (source == null) return;
    final file = await ImagePicker().pickImage(source: source, maxWidth: 800, imageQuality: 85);
    if (file == null) return;
    setState(() => photoError = '');
    try {
      final res = await Api.instance.upload('/me/avatar', 'avatar', await file.readAsBytes(), file.name.isEmpty ? 'avatar.jpg' : file.name);
      app.setUser(User(dataOf(res)));
    } catch (e) {
      if (mounted) setState(() => photoError = app.i18n.errorMessage(e));
    }
  }

  void changeLocale(String l) {
    final app = AppScope.read(context);
    app.setLocale(l);
    Api.instance.patch('/me', {'locale': l}).then((r) => app.setUser(User(dataOf(r)))).catchError((_) {});
  }

  Future<void> revoke(int id) async {
    try {
      await Api.instance.delete('/me/sessions/$id');
    } catch (_) {}
    reload();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    final user = app.user;
    if (user == null) return const SizedBox.shrink();

    Widget cardTitle(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Icon(icon, size: 19, color: c.brand),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: display(size: 17, color: c.ink))),
          ]),
        );

    Widget navRow(String text, VoidCallback onTap, {Color? color}) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
            child: Row(children: [
              Expanded(child: Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color))),
              Icon(Icons.chevron_right_rounded, color: c.muted),
            ]),
          ),
        );

    return PageScaffold(
      onRefresh: () async {
        await app.refreshUser();
        await reload();
      },
      header: PageHeader(
        title: app.t('profile.title'),
        action: const Row(mainAxisSize: MainAxisSize.min, children: [ThemeButton(), SizedBox(width: 8), LangSwitch()]),
        child: Center(
          child: Column(children: [
            Stack(clipBehavior: Clip.none, children: [
              const UserAvatar(size: 84),
              Positioned(
                right: -6,
                bottom: -6,
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  elevation: 2,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: changePhoto,
                    child: SizedBox(
                        width: 36, height: 36, child: Icon(Icons.edit_outlined, size: 17, color: c.forest, semanticLabel: app.t('profile.changePhoto'))),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            Text(user.fullName, textAlign: TextAlign.center, style: display(size: 22, color: Colors.white)),
            const SizedBox(height: 2),
            Text(Fmt.phone(user.phone), style: const TextStyle(fontSize: 14, color: Color(0xFFCFE6D8))),
            Text(app.t('profile.memberSince', {'date': Fmt.monthYear(user.createdAt, app.locale)}),
                style: const TextStyle(fontSize: 13, color: Color(0xFFCFE6D8))),
          ]),
        ),
      ),
      children: [
        if (photoError.isNotEmpty) AlertBox(photoError),
        if (notice.isNotEmpty) AlertBox(notice, kind: AlertKind.success),
        if (user.sensitiveOpsLockedUntil != null)
          AlertBox(app.t('profile.securityLock', {'date': Fmt.dateTime(user.sensitiveOpsLockedUntil, app.locale)}), kind: AlertKind.warning),
        MWCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(app.t('profile.personal'), style: display(size: 17, color: c.ink))),
              Btn(
                label: app.t('profile.edit'),
                kind: BtnKind.ghost,
                icon: Icons.edit_outlined,
                height: 40,
                expand: false,
                onPressed: () => showSheet<void>(
                  context,
                  title: app.t('profile.edit'),
                  builder: (ctx) => _EditProfile(
                    user: user,
                    onSaved: (u) {
                      Navigator.of(ctx).pop();
                      app.setUser(u);
                      setState(() => notice = app.t('profile.saved'));
                    },
                  ),
                ),
              ),
            ]),
            InfoRow(label: app.t('auth.firstName'), child: Text(user.firstName)),
            InfoRow(label: app.t('auth.lastName'), child: Text(user.lastName)),
            InfoRow(label: app.t('auth.phone'), child: Text(Fmt.phone(user.phone))),
            InfoRow(label: app.t('auth.email'), child: Text(user.email ?? '—')),
            InfoRow(label: app.t('auth.birthDate'), last: user.idDocumentType == null, child: Text(Fmt.date(user.birthDate, app.locale))),
            if (user.idDocumentType != null) InfoRow(label: app.t('auth.idType'), last: true, child: Text(app.t('auth.idTypes.${user.idDocumentType}'))),
          ]),
        ),
        MWCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cardTitle(Icons.language_rounded, app.t('profile.language')),
            Segmented<String>(value: app.locale, options: const [('en', 'English'), ('fr', 'Français')], onChanged: changeLocale),
          ]),
        ),
        MWCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cardTitle(c.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined, app.t('profile.appearance')),
            Segmented<String>(
              value: app.theme,
              options: [('light', app.t('profile.themeLight')), ('dark', app.t('profile.themeDark')), ('system', app.t('profile.themeSystem'))],
              onChanged: app.setTheme,
            ),
            const SizedBox(height: 8),
            Text(app.t('profile.themeHint'), style: TextStyle(fontSize: 12.5, color: c.muted)),
          ]),
        ),
        MWCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cardTitle(Icons.shield_outlined, app.t('profile.security')),
            navRow(
              app.t('profile.changePin'),
              () => showSheet<void>(
                context,
                title: app.t('profile.changePin'),
                builder: (ctx) => _ChangePin(onDone: () {
                  Navigator.of(ctx).pop();
                  setState(() => notice = app.t('profile.pinChanged'));
                }),
              ),
            ),
            const _BiometricRow(),
            const SizedBox(height: 8),
            Text(app.t('profile.sessions'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
            if (data == null && loading) const SkelRows(n: 2),
            for (final s in data ?? const <DeviceSession>[])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: s.current ? c.brandSoft : c.field, borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.smartphone_rounded, size: 18, color: s.current ? c.brand : c.ink),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text.rich(TextSpan(children: [
                        TextSpan(text: s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        if (s.current)
                          TextSpan(text: '  ${app.t('profile.thisDevice')}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.brand)),
                      ])),
                      Text(app.t('profile.lastUsed', {'date': s.lastUsedAt != null ? Fmt.dateTime(s.lastUsedAt, app.locale) : app.t('profile.never')}),
                          style: TextStyle(fontSize: 12.5, color: c.muted)),
                    ]),
                  ),
                  if (!s.current) LinkText(app.t('profile.revoke'), color: c.danger, size: 13, onTap: () => revoke(s.id)),
                ]),
              ),
          ]),
        ),
        MWCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cardTitle(Icons.description_outlined, app.t('profile.legal')),
            navRow(app.t('profile.legalTerms'), () => openLegal('cgu')),
            navRow(app.t('profile.legalPrivacy'), () => openLegal('confidentialite')),
            navRow(app.t('profile.legalFees'), () => openLegal('tarifs')),
            navRow(app.t('profile.legalHelp'), () => openLegal('reclamations')),
          ]),
        ),
        Btn(
          label: app.t('nav.logout'),
          kind: BtnKind.danger,
          icon: Icons.logout_rounded,
          onPressed: () => showSheet<void>(
            context,
            title: app.t('nav.logout'),
            builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(app.t('profile.logoutConfirm'), style: const TextStyle(fontSize: 15)),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(child: Btn(label: app.t('common.cancel'), kind: BtnKind.secondary, onPressed: () => Navigator.of(ctx).pop())),
                const SizedBox(width: 10),
                Expanded(
                  child: Btn(
                    label: app.t('nav.logout'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      app.signOut();
                    },
                  ),
                ),
              ]),
            ]),
          ),
        ),
        Center(child: Text('MyWallet · v1.0.0', style: TextStyle(fontSize: 12, color: c.muted))),
      ],
    );
  }
}

class _EditProfile extends StatefulWidget {
  const _EditProfile({required this.user, required this.onSaved});
  final User user;
  final ValueChanged<User> onSaved;
  @override
  State<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<_EditProfile> {
  late final first = TextEditingController(text: widget.user.firstName);
  late final last = TextEditingController(text: widget.user.lastName);
  late final email = TextEditingController(text: widget.user.email ?? '');
  Map<String, List<String>> fields = {};
  String error = '';
  bool busy = false;

  @override
  void dispose() {
    first.dispose();
    last.dispose();
    email.dispose();
    super.dispose();
  }

  String? fe(String k) => fields[k]?.isNotEmpty == true ? fields[k]!.first : null;

  Future<void> save() async {
    final app = AppScope.read(context);
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final res = await Api.instance.patch('/me', {
        'first_name': first.text.trim(),
        'last_name': last.text.trim(),
        'email': email.text.trim().isEmpty ? null : email.text.trim(),
      });
      widget.onSaved(User(dataOf(res)));
    } catch (e) {
      setState(() {
        if (e is ApiError) fields = e.fields;
        error = app.i18n.errorMessage(e);
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MWTextField(label: app.t('auth.firstName'), controller: first, error: fe('first_name'), textCapitalization: TextCapitalization.words),
      const SizedBox(height: 14),
      MWTextField(label: app.t('auth.lastName'), controller: last, error: fe('last_name'), textCapitalization: TextCapitalization.words),
      const SizedBox(height: 14),
      MWTextField(
          label: '${app.t('auth.email')} (${app.t('common.optional')})', controller: email, error: fe('email'), keyboardType: TextInputType.emailAddress),
      if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
      const SizedBox(height: 18),
      Btn(needsNetwork: true, label: app.t('common.save'), loading: busy, onPressed: save),
    ]);
  }
}

class _ChangePin extends StatefulWidget {
  const _ChangePin({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_ChangePin> createState() => _ChangePinState();
}

class _ChangePinState extends State<_ChangePin> {
  String current = '', pin = '', confirm = '', error = '';
  bool busy = false;

  Future<void> save() async {
    final app = AppScope.read(context);
    KeypadController.instance.close();
    setState(() => error = '');
    if (pin.length < 4) return setState(() => error = app.t('auth.pinTooShort'));
    if (pin != confirm) return setState(() => error = app.t('auth.pinMismatch'));
    setState(() => busy = true);
    try {
      await Api.instance.put('/me/pin', {'current_pin': current, 'pin': pin, 'pin_confirmation': confirm});
      widget.onDone();
    } catch (e) {
      setState(() {
        error = app.i18n.errorMessage(e);
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      NumField(label: app.t('profile.currentPin'), kind: NumKind.secret, value: current, autofocus: true, onChanged: (v) => setState(() => current = v)),
      const SizedBox(height: 14),
      NumField(label: app.t('profile.newPin'), kind: NumKind.secret, value: pin, onChanged: (v) => setState(() => pin = v)),
      const SizedBox(height: 14),
      NumField(label: app.t('profile.confirmPin'), kind: NumKind.secret, value: confirm, onChanged: (v) => setState(() => confirm = v)),
      if (error.isNotEmpty) ...[const SizedBox(height: 14), AlertBox(error)],
      const SizedBox(height: 18),
      Btn(needsNetwork: true, label: app.t('common.save'), loading: busy, onPressed: save),
    ]);
  }
}

/// Fingerprint on/off for this phone (Security card).
class _BiometricRow extends StatefulWidget {
  const _BiometricRow();
  @override
  State<_BiometricRow> createState() => _BiometricRowState();
}

class _BiometricRowState extends State<_BiometricRow> {
  bool? available;
  bool on = false;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.read(context);
    final a = await Biometric.instance.available();
    final e = await Biometric.instance.enabledFor(app.user?.phone);
    if (mounted) {
      setState(() {
        available = a;
        on = e;
      });
    }
  }

  Future<void> toggle(bool value) async {
    final app = AppScope.read(context);
    if (busy) return;
    if (!value) {
      setState(() => busy = true);
      await Biometric.instance.disable();
      if (!mounted) return;
      setState(() {
        on = false;
        busy = false;
      });
      toast(context, app.t('bio.disabled'));
      return;
    }
    // 1. The fingerprint works on this phone, 2. the PIN proves it is the account holder.
    if (!await Biometric.instance.prompt(app.t('bio.enableReason'))) return;
    if (!mounted) return;
    final ok = await confirmPin(
      context,
      title: app.t('bio.enableTitle'),
      subtitle: app.t('bio.enableText'),
      onConfirm: (proof) => Biometric.instance.enable(pin: proof['pin'] ?? '', msisdn: app.user?.phone ?? '', name: app.user?.firstName),
    );
    if (!mounted) return;
    if (ok) {
      setState(() => on = true);
      toast(context, app.t('bio.enabled'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = MW.of(context);
    if (available == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.fingerprint_rounded, size: 22, color: c.brand),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(app.t('bio.rowTitle'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(available! ? app.t('bio.rowText') : app.t('bio.unavailable'), style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.35)),
          ]),
        ),
        const SizedBox(width: 8),
        Switch.adaptive(
          value: on,
          activeTrackColor: c.brand,
          onChanged: (available! && !busy) ? toggle : null,
        ),
      ]),
    );
  }
}
