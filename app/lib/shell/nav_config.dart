import '../core/ui/aurea_icons.dart';

class Module {
  const Module(this.path, this.label, this.icon, {this.ownerOnly = false, this.main = false, this.title});
  final String path;
  final String label;
  final AI icon;
  final bool ownerOnly;

  /// Aparece en la barra inferior (pantallas compactas).
  final bool main;
  final String? title;

  String get pageTitle => title ?? label;
}

const modules = [
  Module('/panel', 'Tablero', AI.home, main: true),
  Module('/panel/agenda', 'Agenda', AI.calendar, main: true),
  Module('/panel/clientes', 'Clientes', AI.users, main: true),
  Module('/panel/caja', 'Caja', AI.cash, ownerOnly: true, main: true),
  Module('/panel/recordatorios', 'Recordatorios', AI.bell),
  Module('/panel/servicios', 'Servicios', AI.scissors, ownerOnly: true, title: 'Servicios y extras'),
  Module('/panel/equipo', 'Equipo', AI.badge, ownerOnly: true, title: 'Equipo y horarios'),
  Module('/panel/reportes', 'Reportes', AI.chart, ownerOnly: true),
  Module('/panel/ajustes', 'Ajustes', AI.cog, ownerOnly: true),
];

const creditsModule = Module('/panel/creditos', 'Créditos', AI.camera, title: 'Créditos de imágenes');

List<Module> modulesFor({required bool owner}) => modules.where((m) => owner || !m.ownerOnly).toList();

Module moduleForLocation(String loc) {
  if (loc.startsWith(creditsModule.path)) return creditsModule;
  Module best = modules.first;
  for (final m in modules) {
    if (loc == m.path || loc.startsWith('${m.path}/') || loc.startsWith('${m.path}?')) {
      if (m.path.length >= best.path.length) best = m;
    }
  }
  return best;
}
