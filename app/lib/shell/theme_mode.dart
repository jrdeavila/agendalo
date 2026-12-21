import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Se sobrescribe en main() con la instancia ya cargada.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefsProvider sin inicializar'));

/// Tema claro por defecto (como el mockup); se recuerda entre visitas.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme';

  @override
  ThemeMode build() => ref.read(prefsProvider).getString(_key) == 'dark' ? ThemeMode.dark : ThemeMode.light;

  void toggle() {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    ref.read(prefsProvider).setString(_key, state == ThemeMode.dark ? 'dark' : 'light');
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
