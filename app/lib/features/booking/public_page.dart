import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';
import '../../data/models/models.dart';

/// Marco de las páginas públicas de un negocio.
class PublicPage extends StatelessWidget {
  const PublicPage({super.key, required this.children, this.controller, this.bottom});
  final List<Widget> children;
  final ScrollController? controller;

  /// Barra fija abajo (resumen y botones de la reserva).
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        bottomNavigationBar: bottom == null
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: context.au.surface,
                  border: Border(top: BorderSide(color: context.au.line)),
                  boxShadow: context.au.shadow2,
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860), child: bottom),
                    ),
                  ),
                ),
              ),
        body: AureaBackground(
          child: SafeArea(
            child: SingleChildScrollView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 48),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children),
                ),
              ),
            ),
          ),
        ),
      );
}

class BusinessHeader extends StatelessWidget {
  const BusinessHeader(this.business, {super.key, required this.eyebrow});
  final Business business;
  final String eyebrow;

  @override
  Widget build(BuildContext context) => Row(spacing: 16, children: [
        if (business.logo?.isNotEmpty ?? false) PersonAvatar(business.name, photo: business.logo, size: 72, ring: true),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Eyebrow(eyebrow),
            Text(business.name, style: context.at.d(MediaQuery.sizeOf(context).width < 600 ? 38 : 52, height: 1.1)),
            if (business.address != null) Text(business.address!, style: TextStyle(color: context.au.muted, fontSize: 16)),
          ]),
        ),
      ]);
}
