import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/brand.dart';
import '../core/format/dates.dart';
import '../core/format/formatters.dart';
import '../core/media/cloudinary.dart';
import '../core/ui/ui.dart';
import '../data/repos/catalog_repo.dart';
import '../data/repos/summaries_repo.dart';
import '../data/session.dart';
import '../domain/metrics.dart';
import 'command_palette.dart';
import 'connectivity.dart';
import 'nav_config.dart';
import 'overlays.dart';
import 'theme_mode.dart';

const _headerH = 76.0;
const _bannerH = 38.0;
const _bottomBarH = 68.0;

/// Shell del panel: port de index.template.html (sidebar, header glass, barra inferior, overlays).
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;
    final expanded = width >= 1024;
    final member = ref.watch(membershipProvider).value;
    final owner = member?.isOwner ?? false;
    final module = moduleForLocation(location);
    final online = ref.watch(onlineProvider).value ?? true;
    final pending = ref.watch(pendingWritesProvider).value ?? false;
    final showBanner = !online || pending;
    final topInset = _headerH + (showBanner ? _bannerH : 0);
    final bottomInset = compact ? _bottomBarH + MediaQuery.paddingOf(context).bottom : 0.0;
    final allowed = !module.ownerOnly || owner || member == null;
    final profile = ref.watch(userProfileProvider);
    final noBusiness = profile.hasValue && ref.watch(currentBizIdProvider) == null;
    final admin = ref.watch(isPlatformAdminProvider);
    final isAdmin = admin.value ?? false;
    final biz = ref.watch(businessProvider).value;
    final blocked = biz?.blocked() ?? false;
    final expired = biz?.trialExpired() ?? false;
    // Un super-admin sin negocio propio no tiene nada que hacer en el panel.
    if (noBusiness && isAdmin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/admin');
      });
    }

    void go(String path) => context.go(path);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => showCommandPalette(context, ref),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () => showCommandPalette(context, ref),
        const SingleActivator(LogicalKeyboardKey.keyT, alt: true): () => ref.read(themeModeProvider.notifier).toggle(),
        const CharacterActivator('?'): () {
          final w = FocusManager.instance.primaryFocus?.context?.widget;
          if (w is! EditableText) showShortcutsHelp(context);
        },
        for (final (i, m) in modulesFor(owner: owner).indexed)
          if (i < 9)
            SingleActivator(LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i), alt: true): () => go(m.path),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: AureaBackground(
            child: Row(children: [
              if (!compact) _Sidebar(expanded: expanded, location: location, owner: owner, online: online, pending: pending),
              Expanded(
                child: Stack(children: [
                  // Contenido: se desplaza por debajo del encabezado glass.
                  Positioned.fill(
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        padding: MediaQuery.paddingOf(context).copyWith(top: topInset, bottom: bottomInset),
                      ),
                      child: noBusiness
                          ? PageFrame(
                              child: Column(children: [
                                EmptyView(
                                  title: 'Tu cuenta no tiene un negocio',
                                  message: 'Registra tu negocio para empezar a usar la agenda.',
                                  icon: AI.store,
                                  actionLabel: 'Registrar mi negocio',
                                  onAction: () => go('/registro'),
                                ),
                                TextButton(
                                  onPressed: () => FirebaseAuth.instance.signOut(),
                                  child: const Text('Salir y usar otra cuenta'),
                                ),
                              ]),
                            )
                          : blocked
                          ? PageFrame(
                              child: Column(children: [
                                EmptyView(
                                  title: expired ? 'Tu periodo de prueba terminó' : 'Tu negocio está suspendido',
                                  message: 'Escríbele a la administración de Agéndalo para ${expired ? 'activarlo' : 'reactivarlo'}. Tus datos se conservan.',
                                  icon: AI.lock,
                                  actionLabel: isAdmin ? 'Ir a administración' : null,
                                  onAction: () => go('/admin'),
                                ),
                                TextButton(
                                  onPressed: () => FirebaseAuth.instance.signOut(),
                                  child: const Text('Salir'),
                                ),
                              ]),
                            )
                          : allowed
                          ? child
                          : PageFrame(
                              child: EmptyView(
                                title: 'Tu rol no tiene acceso',
                                message: 'Este módulo es solo para el dueño del negocio.',
                                icon: AI.lock,
                                actionLabel: 'Ir al tablero',
                                onAction: () => go('/panel'),
                              ),
                            ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Column(children: [
                      AnimatedSize(
                        duration: Motion.medium,
                        curve: Motion.gem,
                        child: showBanner ? _ConnectionBanner(online: online) : const SizedBox(width: double.infinity),
                      ),
                      _Header(module: module, owner: owner, compact: compact),
                    ]),
                  ),
                  ToastHost(key: toastHostKey, bottomOffset: compact ? bottomInset + 16 : 24),
                ]),
              ),
            ]),
          ),
          bottomNavigationBar: compact ? _BottomBar(location: location, owner: owner) : null,
          extendBody: true,
        ),
      ),
    );
  }
}

/// Marco estándar de cada módulo: `main px-4 sm:px-6 lg:px-8 py-6 max-w-[1560px]`, desplazable.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child, this.scroll = true});
  final Widget child;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final pad = MediaQuery.paddingOf(context);
    final h = w >= 1024 ? 32.0 : (w >= 600 ? 24.0 : 16.0);
    final body = Center(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1560), child: child),
    );
    final insets = EdgeInsets.fromLTRB(h, pad.top + 24, h, pad.bottom + (w < 600 ? 48 : 48));
    if (!scroll) return Padding(padding: insets, child: body);
    return SingleChildScrollView(padding: insets, child: body);
  }
}

// ------------------------------------------------------------------ SIDEBAR

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.expanded, required this.location, required this.owner, required this.online, required this.pending});
  final bool expanded;
  final String location;
  final bool owner;
  final bool online;
  final bool pending;

  /// El menú es azul noche en los dos temas: el ancla de color de la marca.
  static final _theme = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) => Theme(
        data: _theme,
        // Material transparente: que los textos sin color tomen el del menú y no el de la página.
        child: Material(type: MaterialType.transparency, child: Builder(builder: _panel)),
      );

  Widget _panel(BuildContext context) {
    final c = context.au;
    final current = moduleForLocation(location);
    final mods = modulesFor(owner: owner);
    return AnimatedContainer(
      duration: Motion.medium,
      curve: Motion.gem,
      width: expanded ? 256 : 72,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Logo
        GestureDetector(
          onTap: () => context.go('/panel'),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(spacing: 12, children: [
                const _BrandBadge(size: 40, radius: 12),
                if (expanded)
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(Brand.name, style: context.at.d(24, height: 1)),
                      Text('BY R&F SOLUTIONS', style: TextStyle(fontSize: 9.9, letterSpacing: 2, color: c.muted)),
                    ]),
                  ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(left: 8),
            children: [
              for (final (i, m) in mods.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Tooltip(
                    message: expanded ? '' : m.label,
                    child: NavItem(
                      icon: m.icon,
                      label: m.label,
                      showLabel: expanded,
                      selected: current.path == m.path,
                      highlight: Colors.white,
                      indicator: AureaColors.sol,
                      onTap: () => context.go(m.path),
                      trailing: i < 9 ? Kbd('Alt+${i + 1}') : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (expanded)
          AureaCard(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(spacing: 8, children: [
                LiveDot(off: !online),
                Text(online ? 'En línea' : 'Sin conexión', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              ]),
              const SizedBox(height: 4),
              Text(
                pending
                    ? 'Cambios pendientes por sincronizar'
                    : (online ? 'Todo sincronizado · ${formatHour(DateTime.now())}' : 'Puedes seguir trabajando'),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            ]),
          )
        else
          Center(child: Tooltip(message: online ? 'En línea' : 'Sin conexión', child: LiveDot(off: !online))),
      ]),
    );
  }
}

// ------------------------------------------------------------------ HEADER

class _Header extends ConsumerWidget {
  const _Header({required this.module, required this.owner, required this.compact});
  final Module module;
  final bool owner;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final w = MediaQuery.sizeOf(context).width;
    final biz = ref.watch(businessProvider).value;
    final user = ref.watch(authStateProvider).value;
    final profile = ref.watch(userProfileProvider).value;
    final name = (profile?['name'] as String?) ?? user?.displayName ?? user?.email ?? '';
    final dark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final h = w >= 1024 ? 32.0 : (w >= 600 ? 24.0 : 16.0);

    return SizedBox(
      height: _headerH,
      child: GlassPanel(
        radius: 0,
        border: false,
        shadow: false,
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: h, vertical: 10),
            child: Row(spacing: 12, children: [
              if (compact) const _BrandBadge(size: 34, radius: 10),
              Flexible(
                fit: FlexFit.tight,
                flex: 0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: w < 600 ? w * .42 : 360),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (!compact) Eyebrow('${biz?.name ?? Brand.name} · panel'),
                    AnimatedSwitcher(
                      duration: Motion.medium,
                      child: Text(
                        module.pageTitle,
                        key: ValueKey(module.path),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.at.d(compact ? 27 : 30, height: 1.15),
                      ),
                    ),
                  ]),
                ),
              ),
              if (!compact) const SizedBox(width: 12),
              compact
                  ? const Spacer()
                  : Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 0, maxWidth: 300),
                        child: _SearchButton(onTap: () => showCommandPalette(context, ref)),
                      ),
                    ),
              if (compact) AureaButton.icon(AI.search, tooltip: 'Buscar (Ctrl K)', onPressed: () => showCommandPalette(context, ref)),
              if (!compact) const Spacer(),
              if (w >= 900 && owner) const _CashMini(),
              if (!compact)
                AureaButton.icon(
                  dark ? AI.sun : AI.moon,
                  tooltip: dark ? 'Tema claro (Alt T)' : 'Tema oscuro (Alt T)',
                  onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
                ),
              if (owner && biz != null && biz.status == 'trial' && !biz.trialExpired())
                StatusChip(
                  compact ? '${biz.trialDaysLeft()} d' : 'Prueba: ${biz.trialDaysLeft()} d',
                  tone: Tone.gold,
                ),
              _AvatarButton(name: name, role: owner ? 'Dueño' : 'Equipo', compact: compact),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return AureaButton(
      onPressed: onTap,
      tooltip: 'Buscar o ejecutar un comando',
      foreground: c.muted,
      expand: true,
      icon: AI.search,
      label: 'Buscar o ejecutar…',
      trailingIcon: null,
    );
  }
}

/// Mini-widget "Caja de hoy" (reemplaza la cotización del oro del mockup).
class _CashMini extends ConsumerWidget {
  const _CashMini();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    final map = ref.watch(summariesProvider).value ?? const {};
    final series = dailySeries(map, DateTime.now(), 31);
    final today = series.last.income;
    final prev = series.sublist(0, 30).where((d) => d.income > 0).toList();
    final avg = prev.isEmpty ? 0 : prev.fold<int>(0, (t, d) => t + d.income) / prev.length;
    final delta = pctChange(today, avg);
    return Tooltip(
      message: 'Ingresos cobrados hoy vs. promedio diario de 30 días',
      child: GestureDetector(
        onTap: () => context.go('/panel/caja'),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AureaCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(spacing: 12, mainAxisSize: MainAxisSize.min, children: [
              Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('CAJA DE HOY', style: TextStyle(fontSize: 9.9, letterSpacing: 1.6, color: c.muted, height: 1)),
                const SizedBox(height: 2),
                CountUp(today, format: CountFormat.cop, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              ]),
              Sparkline(values: series.skip(17).map((d) => d.income).toList()),
              StatusChip('${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1).replaceAll('.', ',')} %',
                  tone: delta >= 0 ? Tone.ok : Tone.bad),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Logo del negocio (Cloudinary) o, si no tiene, el isotipo de Agéndalo.
class _BrandBadge extends ConsumerWidget {
  const _BrandBadge({required this.size, required this.radius});
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logo = ref.watch(businessProvider).value?.logo;
    final badge = AppMark(size: size);
    if (logo == null || logo.isEmpty) return badge;
    final c = context.au;
    final px = size * MediaQuery.devicePixelRatioOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.lineStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        cloudinaryUrl(logo, width: px, height: px, crop: 'c_fit'),
        fit: BoxFit.contain,
        errorBuilder: (context, _, _) => badge,
      ),
    );
  }
}

/// Foto del profesional vinculado al usuario (si tiene), para el avatar del encabezado.
final _myPhotoProvider = Provider<String?>((ref) {
  final staffId = ref.watch(membershipProvider).value?.staffId;
  if (staffId == null) return null;
  final staff = ref.watch(staffProvider).value ?? const [];
  return staff.where((s) => s.id == staffId).firstOrNull?.photo;
});

class _AvatarButton extends ConsumerWidget {
  const _AvatarButton({required this.name, required this.role, required this.compact});
  final String name;
  final String role;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Tooltip(
      message: 'Menú de usuario',
      child: GestureDetector(
        onTap: () => _openMenu(context, ref),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: PersonAvatar(name, photo: ref.watch(_myPhotoProvider), size: 40),
        ),
      ),
    );
  }

  void _openMenu(BuildContext context, WidgetRef ref) {
    final hostContext = context;
    final isAdmin = ref.read(isPlatformAdminProvider).value ?? false;
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.transparent,
      transitionDuration: Motion.medium,
      pageBuilder: (context, a, s) {
        final c = context.au;
        void close() => Navigator.pop(context);
        return SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(hostContext).top + _headerH - 8, right: 16),
              child: SizedBox(
                width: 288,
                child: Pop(
                  child: Material(
                    type: MaterialType.transparency,
                    child: GlassPanel(
                      padding: const EdgeInsets.all(8),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                          child: Row(spacing: 12, children: [
                            PersonAvatar(name, photo: ref.read(_myPhotoProvider), size: 36),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(role, style: TextStyle(fontSize: 12, color: c.muted)),
                              ]),
                            ),
                          ]),
                        ),
                        Divider(color: c.line, height: 16),
                        NavItem(icon: AI.moon, label: 'Cambiar tema', selected: false, onTap: () {
                          close();
                          ref.read(themeModeProvider.notifier).toggle();
                        }),
                        NavItem(icon: AI.star, label: 'Atajos de teclado', selected: false, onTap: () {
                          close();
                          showShortcutsHelp(hostContext);
                        }),
                        NavItem(icon: AI.camera, label: 'Créditos de imágenes', selected: false, onTap: () {
                          close();
                          hostContext.go(creditsModule.path);
                        }),
                        if (isAdmin)
                          NavItem(icon: AI.shield, label: 'Administración', selected: false, onTap: () {
                            close();
                            hostContext.go('/admin');
                          }),
                        NavItem(icon: AI.logout, label: 'Salir', selected: false, onTap: () {
                          close();
                          FirebaseAuth.instance.signOut();
                        }),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final syncing = online; // en línea pero con escrituras pendientes → sincronizando
    return Container(
      height: _bannerH,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(syncing ? c.infoBg : c.warnBg, c.bg),
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Semantics(
        liveRegion: true,
        child: Row(spacing: 12, children: [
          syncing ? const GoldSpinner() : AIcon(AI.wifioff, size: 16, color: c.warn),
          Expanded(
            child: Text(
              syncing
                  ? 'Sincronizando cambios…'
                  : 'Sin conexión. Puedes seguir trabajando: los cambios se guardan y se envían al reconectar.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: syncing ? c.info : c.warn),
            ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ BOTTOM BAR

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.location, required this.owner});
  final String location;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final current = moduleForLocation(location);
    final mods = modulesFor(owner: owner);
    final main = mods.where((m) => m.main).take(4).toList();
    final more = mods.where((m) => !main.contains(m)).toList();

    Widget tab(AI icon, String label, bool sel, VoidCallback onTap) => Expanded(
          child: Semantics(
            selected: sel,
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(mainAxisSize: MainAxisSize.min, spacing: 4, children: [
                  AnimatedScale(
                    scale: sel ? 1.1 : 1,
                    duration: Motion.fast,
                    child: AIcon(icon, color: sel ? c.gold : c.muted),
                  ),
                  Text(label, style: TextStyle(fontSize: 10.9, fontWeight: FontWeight.w500, color: sel ? c.gold : c.muted)),
                ]),
              ),
            ),
          ),
        );

    return GlassPanel(
      radius: 0,
      border: false,
      shadow: false,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Row(children: [
              for (final m in main) tab(m.icon, m.label, current.path == m.path, () => context.go(m.path)),
              tab(AI.dots, 'Más', more.any((m) => m.path == current.path), () => _openMore(context, more)),
            ]),
          ),
        ),
      ),
    );
  }

  void _openMore(BuildContext context, List<Module> more) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .4),
      showDragHandle: false,
      builder: (sheetContext) {
        final c = sheetContext.au;
        return Pop(
          child: GlassPanel(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(ARadius.card)),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.15,
              children: [
                for (final m in [...more, creditsModule])
                  AureaCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      context.go(m.path);
                    },
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [
                      AIcon(m.icon, size: 25.6, color: c.gold),
                      Text(m.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.6)),
                    ]),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ AYUDA

void showShortcutsHelp(BuildContext context) {
  const rows = [
    ('Ctrl K', 'Buscar o ejecutar un comando'),
    ('Alt 1–9', 'Ir a un módulo'),
    ('Alt T', 'Cambiar entre tema claro y oscuro'),
    ('?', 'Mostrar esta ayuda'),
    ('Esc', 'Cerrar ventanas y paneles'),
  ];
  showAureaModal(
    context,
    eyebrow: 'Ayuda',
    title: 'Atajos de teclado',
    maxWidth: 460,
    builder: (context) => ModalBody(
      child: Column(spacing: 10, children: [
        for (final (k, d) in rows)
          Row(children: [SizedBox(width: 90, child: Align(alignment: Alignment.centerLeft, child: Kbd(k))), Expanded(child: Text(d))]),
      ]),
    ),
  );
}

/// Formato compartido de cifras para el encabezado.
String copShort(int v) => formatCop(v);
