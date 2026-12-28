import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';
import '../../data/models/models.dart';

/// Marco de las páginas públicas de un negocio.
class PublicPage extends StatelessWidget {
  const PublicPage({super.key, required this.children, this.controller});
  final List<Widget> children;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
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
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Eyebrow(eyebrow),
        Text(business.name, style: context.at.d(52, height: 1.1)),
        if (business.address != null) Text(business.address!, style: TextStyle(color: context.au.muted, fontSize: 16)),
      ]);
}
