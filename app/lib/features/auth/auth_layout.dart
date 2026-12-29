import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../core/ui/ui.dart';

/// Layout del login del mockup: foto con gradiente y titular a la izquierda (≥1024 px),
/// formulario a la derecha sobre el fondo marfil con halos.
class AuthSplitLayout extends StatelessWidget {
  const AuthSplitLayout({super.key, required this.child, this.photo = 'agendalo/base/login-barbershop', this.maxWidth = 440});
  final Widget child;
  final String photo;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    final form = SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AureaBackground(
        child: wide
            ? Row(children: [
                Expanded(child: _PhotoSide(photo: photo)),
                Expanded(child: form),
              ])
            : form,
      ),
    );
  }
}

class _PhotoSide extends StatelessWidget {
  const _PhotoSide({required this.photo});
  final String photo;

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xFFF5F6F8);
    return Stack(fit: StackFit.expand, children: [
      TintedPhoto(photo, zoomOnHover: false, semanticLabel: 'Interior de un negocio de belleza'),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x33000000), Color(0x1A000000), Color(0xB3000000)],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(48),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(spacing: 12, children: [
            const AppMark(size: 44),
            Text(Brand.name, style: context.at.d(30, color: cream)),
          ]).reveal(0),
          const Spacer(),
          Text('Cada cita,\ncada cliente,', style: context.at.d(54, color: cream, height: 1.05)).reveal(1),
          // Sobre la foto oscura: amarillo, que ahí sí contrasta.
          Text('bajo control.', style: context.at.d(54, color: AureaColors.sol, height: 1.1)).reveal(2),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Text(
              'La agenda, la caja y los recordatorios de tu spa, barbería o salón en un solo lugar. Sin libreta, sin olvidos.',
              style: TextStyle(color: cream.withValues(alpha: .85), fontSize: 15, height: 1.5),
            ),
          ).reveal(3),
          const SizedBox(height: 24),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in ['Agenda por profesional', 'Caja diaria', 'Recordatorios por WhatsApp'])
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withValues(alpha: .25)),
                ),
                child: Text(t, style: const TextStyle(color: cream, fontSize: 12.5)),
              ),
          ]).reveal(4),
        ]),
      ),
    ]);
  }
}
