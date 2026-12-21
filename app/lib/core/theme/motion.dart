import 'package:flutter/animation.dart';

/// Movimiento del mockup: solo transform y opacity, curva --ease-gem.
abstract final class Motion {
  /// cubic-bezier(0.22, 1, 0.36, 1)
  static const gem = Cubic(0.22, 1, 0.36, 1);

  static const fast = Duration(milliseconds: 200); // .btn transform
  static const short = Duration(milliseconds: 250);
  static const medium = Duration(milliseconds: 350); // .card, .pop
  static const long = Duration(milliseconds: 500); // .view
  static const reveal = Duration(milliseconds: 600); // .reveal rise
  static const stagger = Duration(milliseconds: 60); // --i × 60ms
  static const drawer = Duration(milliseconds: 450);
  static const backdrop = Duration(milliseconds: 300);

  // Alias usados por pantallas existentes.
  static const emphasized = gem;
  static const emphasizedDecelerate = gem;
  static const emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);
}
