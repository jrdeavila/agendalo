import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/brand.dart';
import '../../core/format/formatters.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import 'auth_layout.dart';
import 'auth_providers.dart';

/// Usuarios sembrados por `make seed` (solo emuladores / debug).
const _demoAccounts = [
  ('dueno@demo.co', 'Dueño', 'Andrés · Barbería El Mono', AI.store, 'Todos los módulos'),
  ('barbero@demo.co', 'Barbero', 'Kevin · equipo', AI.scissors, 'Agenda, clientes y recordatorios'),
  ('admin@demo.co', 'Super-admin', 'Plataforma', AI.shield, 'Sin negocio propio'),
];
const _demoPassword = 'demo1234';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;
  String? _demoLoading;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn(String email, String password) async {
    setState(() => _error = null);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
      // El router redirige a /panel al detectar la sesión.
    } catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    await _signIn(_email.text.trim(), _password.text);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _demo(String email) async {
    setState(() => _demoLoading = email);
    _email.text = email;
    _password.text = _demoPassword;
    await _signIn(email, _demoPassword);
    if (mounted) setState(() => _demoLoading = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    var i = 0;
    return AuthSplitLayout(
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!wide)
              Row(spacing: 12, children: [
                const GoldBadge(size: 44, radius: 12),
                Text(Brand.name, style: context.at.d(30)),
              ]).reveal(i++),
            if (!wide) const SizedBox(height: 28),
            const Eyebrow('Panel del negocio').reveal(i++),
            const SizedBox(height: 6),
            Text('Bienvenido de nuevo', style: context.at.d(40, height: 1.1)).reveal(i++),
            const SizedBox(height: 6),
            Text('Ingresa para ver tu agenda de hoy.', style: TextStyle(color: c.muted)).reveal(i++),
            const SizedBox(height: 28),
            GlowTextField(
              label: 'Correo',
              icon: AI.mail,
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              validator: Validators.email,
            ).reveal(i++),
            const SizedBox(height: 16),
            GlowTextField(
              label: 'Contraseña',
              icon: AI.lock,
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: Validators.password,
            ).reveal(i++),
            AnimatedSize(
              duration: Motion.medium,
              curve: Motion.gem,
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Row(spacing: 8, children: [
                          AIcon(AI.alert, size: 16, color: c.bad),
                          Expanded(child: Text(_error!, style: TextStyle(color: c.bad, fontSize: 13.5))),
                        ]),
                      ),
                    ).pop(),
            ),
            const SizedBox(height: 20),
            AureaButton.gold(label: 'Entrar', trailingIcon: AI.chev, loading: _loading, expand: true, onPressed: _submit).reveal(i++),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('¿Tienes un negocio?', style: TextStyle(color: c.ink2)),
              TextButton(onPressed: () => context.go('/registro'), child: const Text('Regístralo gratis')),
            ]).reveal(i++),
            if (kDebugMode) ...[
              const SizedBox(height: 24),
              Row(spacing: 12, children: [
                Expanded(child: Divider(color: c.line)),
                Text('ACCESOS DE PRUEBA', style: context.at.label),
                Expanded(child: Divider(color: c.line)),
              ]).reveal(i++),
              const SizedBox(height: 12),
              for (final (email, role, who, icon, scope) in _demoAccounts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AureaCard(
                    padding: const EdgeInsets.all(12),
                    onTap: _demoLoading == null ? () => _demo(email) : null,
                    child: Row(spacing: 12, children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.line)),
                        alignment: Alignment.center,
                        child: AIcon(icon, color: c.gold),
                      ),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('$role · $who', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          Text('$email · $scope', style: TextStyle(fontSize: 12, color: c.muted)),
                        ]),
                      ),
                      _demoLoading == email ? const GoldSpinner() : AIcon(AI.chev, size: 16, color: c.muted),
                    ]),
                  ),
                ).reveal(i++),
              Text('Contraseña de todos: $_demoPassword · requiere `make seed`', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
              TextButton(onPressed: () => context.go('/dev/gallery'), child: const Text('Galería de componentes')),
            ],
          ]),
        ),
      ),
    );
  }
}
