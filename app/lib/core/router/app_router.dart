import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/admin_screen.dart';
import '../../features/agenda/agenda_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/booking/booking_screen.dart';
import '../../features/booking/my_appointments_screen.dart';
import '../../features/cash/cash_screen.dart';
import '../../features/clients/clients_screen.dart';
import '../../features/credits/credits_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/dev/gallery_screen.dart';
import '../../features/onboarding/register_business_screen.dart';
import '../../features/reminders/reminders_screen.dart';
import '../../features/reports/reports_screen.dart';
import '../../features/services/services_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/team/team_screen.dart';
import '../../shell/app_shell.dart';
import '../ui/motion_fx.dart';
import 'transitions.dart';

/// Re-evalúa las redirecciones cuando cambia la sesión.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh() {
    _sub = FirebaseAuth.instance.authStateChanges().listen((_) => notifyListeners());
  }
  late final StreamSubscription<User?> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

/// Personal del negocio = sesión no anónima (los clientes de la reserva pública serán anónimos).
bool get _isStaffSignedIn {
  final u = FirebaseAuth.instance.currentUser;
  return u != null && !u.isAnonymous;
}

final _shellKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

GoRoute _module(String path, Widget Function(GoRouterState s) build) =>
    GoRoute(path: path, pageBuilder: (c, s) => viewInPage(s, build(s)));

// /n/:slug/… es la parte pública de cada negocio: no exige sesión.
GoRouter buildRouter() => GoRouter(
      initialLocation: '/',
      refreshListenable: _AuthRefresh(),
      redirect: (context, state) {
        final loc = state.matchedLocation;
        const login = '/panel/ingreso';
        if (loc == '/') return _isStaffSignedIn ? '/panel' : login;
        if (loc == login) return _isStaffSignedIn ? '/panel' : null;
        if ((loc.startsWith('/panel') || loc == '/admin') && !_isStaffSignedIn) return login;
        return null;
      },
      routes: [
        GoRoute(path: '/', builder: (_, _) => const SizedBox.shrink()), // siempre redirige
        GoRoute(path: '/panel/ingreso', pageBuilder: (c, s) => fadeThroughPage(s, const LoginScreen())),
        GoRoute(path: '/registro', pageBuilder: (c, s) => sharedAxisPage(s, const RegisterBusinessScreen())),
        // Enlaces anteriores y la raíz de cada negocio.
        GoRoute(path: '/b/:slug', redirect: (_, s) => '/n/${s.pathParameters['slug']}/reservar'),
        GoRoute(path: '/n/:slug', redirect: (_, s) => s.uri.pathSegments.where((p) => p.isNotEmpty).length == 2 ? '/n/${s.pathParameters['slug']}/reservar' : null, routes: [
          GoRoute(path: 'reservar', pageBuilder: (c, s) => fadeThroughPage(s, BookingScreen(slug: s.pathParameters['slug']!))),
          GoRoute(path: 'mis-citas', pageBuilder: (c, s) => fadeThroughPage(s, MyAppointmentsScreen(slug: s.pathParameters['slug']!))),
        ]),
        GoRoute(path: '/admin', pageBuilder: (c, s) => fadeThroughPage(s, const AdminScreen())),
        ShellRoute(
          navigatorKey: _shellKey,
          pageBuilder: (c, s, child) => fadeThroughPage(s, AppShell(location: s.uri.toString(), child: child), key: const ValueKey('shell')),
          routes: [
            _module('/panel', (s) => const DashboardScreen()),
            _module('/panel/agenda', (s) => AgendaScreen(openApptId: s.uri.queryParameters['appt'])),
            _module('/panel/caja', (s) => const CashScreen()),
            GoRoute(
              path: '/panel/clientes',
              // misma página al cambiar ?id= → no repite la transición de entrada
              pageBuilder: (c, s) => viewInPage(s, ClientsScreen(selectedId: s.uri.queryParameters['id']), key: const ValueKey('clientes')),
            ),
            _module('/panel/recordatorios', (s) => const RemindersScreen()),
            _module('/panel/servicios', (s) => const ServicesScreen()),
            _module('/panel/equipo', (s) => const TeamScreen()),
            _module('/panel/reportes', (s) => const ReportsScreen()),
            _module('/panel/ajustes', (s) => const SettingsScreen()),
            _module('/panel/creditos', (s) => const CreditsScreen()),
          ],
        ),
        if (kDebugMode)
          GoRoute(path: '/dev/gallery', pageBuilder: (c, s) => sharedAxisPage(s, const GalleryScreen())),
      ],
    );
