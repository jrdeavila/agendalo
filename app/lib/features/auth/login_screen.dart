import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/brand.dart';
import '../../core/ui/ui.dart';
import 'auth_layout.dart';
import 'auth_providers.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _loading = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await signInWithGoogle();
      // El router redirige a /panel al detectar la sesión.
    } catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    var i = 0;
    return AuthSplitLayout(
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
        AureaButton.gold(label: 'Continuar con Google', trailingIcon: AI.chev, loading: _loading, expand: true, onPressed: _signIn).reveal(i++),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('¿Tienes un negocio?', style: TextStyle(color: c.ink2)),
          TextButton(onPressed: () => context.go('/registro'), child: const Text('Regístralo gratis')),
        ]).reveal(i++),
        if (kDebugMode)
          TextButton(onPressed: () => context.go('/dev/gallery'), child: const Text('Galería de componentes')),
      ]),
    );
  }
}
