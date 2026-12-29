import 'package:animations/animations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/booking_link.dart';
import '../../core/format/formatters.dart';
import '../../core/format/slug.dart';
import '../../core/ui/ui.dart';
import '../../core/widgets/fields/glow_text_field.dart';
import '../../core/widgets/step_progress.dart';
import '../auth/auth_layout.dart';
import '../auth/auth_providers.dart';

enum BusinessCategory {
  barberia('Barbería', AI.scissors),
  peluqueria('Peluquería', AI.user),
  spa('Spa', AI.spa),
  unas('Uñas', AI.sparkle),
  estetica('Estética', AI.star),
  otro('Otro', AI.store);

  const BusinessCategory(this.label, this.icon);
  final String label;
  final AI icon;
}

/// Registro del negocio en 3 pasos con transición SharedAxis entre pasos.
/// Al finalizar ingresa con Google y, en un batch, negocio + members + slugs + users (ver firestore.rules).
class RegisterBusinessScreen extends StatefulWidget {
  const RegisterBusinessScreen({super.key});

  @override
  State<RegisterBusinessScreen> createState() => _RegisterBusinessScreenState();
}

class _RegisterBusinessScreenState extends State<RegisterBusinessScreen> {
  /// La sesión anónima de una reserva no cuenta como cuenta del negocio.
  User? get _account {
    final u = FirebaseAuth.instance.currentUser;
    return u == null || u.isAnonymous ? null : u;
  }

  static const _labels = ['Negocio', 'Contacto', 'Tu cuenta'];
  final _forms = List.generate(3, (_) => GlobalKey<FormState>());

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _owner = TextEditingController();

  int _step = 0;
  bool _reverse = false;
  bool _done = false;
  bool _creating = false;
  String _createdSlug = '';
  BusinessCategory? _category;
  bool _categoryError = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {})); // vista previa del link en vivo
    _owner.text = _account?.displayName ?? '';
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _owner]) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    final okForm = _forms[_step].currentState!.validate();
    final okCategory = _step != 0 || _category != null;
    setState(() => _categoryError = !okCategory);
    if (!okForm || !okCategory) return;
    if (_step == 2) {
      _create();
      return;
    }
    setState(() {
      _reverse = false;
      _step++;
    });
  }

  /// Primer slug libre: el-mono, el-mono-2, el-mono-3…
  Future<String> _availableSlug(FirebaseFirestore db, String base) async {
    final root = base.length < 3 ? 'negocio-$base' : base;
    for (var i = 1; i <= 20; i++) {
      final candidate = i == 1 ? root : '$root-$i';
      if (!(await db.doc('slugs/$candidate').get()).exists) return candidate;
    }
    return '$root-${DateTime.now().millisecondsSinceEpoch % 100000}';
  }

  Future<void> _create() async {
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      // Primero el ingreso: la ventana de Google debe salir directamente del toque.
      final user = _account ?? (await signInWithGoogle()).user!;
      final db = FirebaseFirestore.instance;
      // Una cuenta con negocio va a su panel: registrar otro taparía el que ya tiene.
      final profile = await db.doc('users/${user.uid}').get();
      if (profile.data()?['defaultBizId'] != null) {
        if (mounted) context.go('/panel');
        return;
      }

      final slug = await _availableSlug(db, slugify(_name.text));
      final biz = db.collection('businesses').doc();
      final batch = db.batch()
        ..set(biz, {
          'name': _name.text.trim(),
          'slug': slug,
          'category': _category!.name,
          'ownerUid': user.uid,
          'status': 'trial',
          'whatsapp': normalizeColombianMobile(_phone.text),
          'address': _address.text.trim(),
          'timezone': 'America/Bogota',
          'rebookOptions': [7, 15, 21, 30],
          'createdAt': FieldValue.serverTimestamp(),
        })
        ..set(biz.collection('members').doc(user.uid), {
          'role': 'owner',
          'name': _owner.text.trim(),
          'email': user.email,
        })
        ..set(db.doc('slugs/$slug'), {'bizId': biz.id})
        ..set(db.doc('users/${user.uid}'), {
          'name': _owner.text.trim(),
          'email': user.email,
          'defaultBizId': biz.id,
          'bizIds': [biz.id],
        });
      await batch.commit();
      if (!mounted) return;
      setState(() {
        _createdSlug = slug;
        _done = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _back() {
    if (_step == 0) {
      context.go('/');
      return;
    }
    setState(() {
      _reverse = true;
      _step--;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return AuthSplitLayout(
      maxWidth: 500,
      child: AnimatedSwitcher(
        duration: Motion.long,
        switchInCurve: Motion.gem,
        child: _done
            ? _Success(slug: _createdSlug)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  AureaButton.icon(AI.chevleft, kind: ButtonKind.ghost, tooltip: _step == 0 ? 'Volver al ingreso' : 'Paso anterior', onPressed: _back),
                  const SizedBox(width: 8),
                  const Expanded(child: Eyebrow('Registra tu negocio · gratis')),
                ]).reveal(0),
                const SizedBox(height: 16),
                StepProgress(step: _step, total: 3, labels: _labels).reveal(1),
                const SizedBox(height: 24),
                PageTransitionSwitcher(
                  duration: Motion.long,
                  reverse: _reverse,
                  layoutBuilder: (entries) => Stack(children: entries),
                  transitionBuilder: (child, a, s) => SharedAxisTransition(
                    animation: a,
                    secondaryAnimation: s,
                    transitionType: SharedAxisTransitionType.horizontal,
                    fillColor: Colors.transparent,
                    child: child,
                  ),
                  child: Form(key: _forms[_step], child: KeyedSubtree(key: ValueKey(_step), child: _stepBody(context))),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(spacing: 8, children: [
                      AIcon(AI.alert, size: 16, color: c.bad),
                      Expanded(child: Text(_error!, style: TextStyle(color: c.bad))),
                    ]),
                  ).pop(),
                const SizedBox(height: 24),
                AureaButton.gold(
                  label: _step < 2
                      ? 'Continuar'
                      : _account == null
                          ? 'Crear mi negocio con Google'
                          : 'Crear mi negocio',
                  trailingIcon: _step == 2 ? AI.sparkle : AI.chev,
                  loading: _creating,
                  expand: true,
                  onPressed: _next,
                ).reveal(2),
              ]),
      ),
    );
  }

  Widget _stepBody(BuildContext context) {
    final c = context.au;
    final h = context.at.d(32, height: 1.15);
    const gap = SizedBox(height: 16);

    switch (_step) {
      case 0:
        final slug = slugify(_name.text);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('¿Cómo se llama tu negocio?', style: h),
          gap,
          GlowTextField(
            label: 'Nombre del negocio',
            icon: AI.store,
            controller: _name,
            textInputAction: TextInputAction.done,
            validator: (v) => Validators.required(v, 'Ponle nombre a tu negocio'),
          ),
          AnimatedSwitcher(
            duration: Motion.medium,
            child: slug.length < 3
                ? const SizedBox(height: 16)
                : Padding(
                    key: const ValueKey('slug'),
                    padding: const EdgeInsets.only(top: 8, left: 4, bottom: 16),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: 'Tu link de reservas: ', style: TextStyle(fontSize: 13, color: c.muted)),
                      TextSpan(
                        text: bookingLink(slug),
                        style: TextStyle(fontSize: 13, color: c.gold, fontWeight: FontWeight.w700),
                      ),
                    ])),
                  ),
          ),
          Text('CATEGORÍA', style: context.at.label),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final cat in BusinessCategory.values)
              SelectTile(
                icon: cat.icon,
                label: cat.label,
                selected: _category == cat,
                onTap: () => setState(() {
                  _category = cat;
                  _categoryError = false;
                }),
              ),
          ]),
          if (_categoryError)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Elige una categoría', style: TextStyle(fontSize: 13, color: c.bad)),
            ).animate().fadeIn(duration: Motion.short).shakeX(hz: 5, amount: 4),
        ]);
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('¿Dónde te encuentran?', style: h),
          gap,
          GlowTextField(
            label: 'WhatsApp del negocio',
            icon: AI.chat,
            prefixText: '+57 ',
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: const [ColombianPhoneFormatter()],
            validator: Validators.phone,
            textInputAction: TextInputAction.next,
          ),
          gap,
          GlowTextField(
            label: 'Dirección',
            hint: 'Ej: Cra 9 #16-25, Centro, Valledupar',
            icon: AI.home,
            controller: _address,
            validator: (v) => Validators.required(v, 'Tus clientes necesitan saber dónde llegar'),
          ),
        ]);
      default:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Crea tu cuenta de administrador', style: h),
          gap,
          GlowTextField(
            label: 'Tu nombre',
            icon: AI.user,
            controller: _owner,
            autofillHints: const [AutofillHints.name],
            validator: (v) => Validators.required(v, '¿Cómo te llamas?'),
          ),
          gap,
          Text(
            switch (_account?.email) {
              final email? => 'Entrarás con $email.',
              null => 'Al crear el negocio eliges la cuenta de Google con la que vas a entrar.',
            },
            style: TextStyle(fontSize: 13, color: c.muted),
          ),
        ]);
    }
  }
}

class _Success extends StatelessWidget {
  const _Success({required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Sparkle(
        child: Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: c.goldStops, stops: const [0, .35, .52, .68, 1]),
            boxShadow: const [BoxShadow(color: Color(0x66D99F00), blurRadius: 32, offset: Offset(0, 12))],
          ),
          child: const Icon(Icons.check_rounded, size: 64, color: Color(0xFF0B1F3A))
              .animate()
              .scale(delay: 250.ms, duration: 500.ms, curve: Curves.elasticOut, begin: Offset.zero),
        ).animate().scale(duration: 450.ms, curve: Curves.easeOutBack).then().shimmer(duration: 1200.ms),
      ),
      const SizedBox(height: 24),
      Text('¡Tu negocio está listo!', style: context.at.d(38), textAlign: TextAlign.center).reveal(1),
      const SizedBox(height: 8),
      Text('Comparte tu link y empieza a recibir reservas:', style: TextStyle(color: c.muted), textAlign: TextAlign.center).reveal(2),
      const SizedBox(height: 4),
      SelectableText(bookingLink(slug), textAlign: TextAlign.center, style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)).reveal(3),
      const SizedBox(height: 32),
      AureaButton.gold(label: 'Ir a mi panel', trailingIcon: AI.chev, onPressed: () => context.go('/panel')).reveal(4),
    ]);
  }
}
