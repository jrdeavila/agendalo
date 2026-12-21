import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ui/ui.dart';
import '../../shell/app_shell.dart';

class Credit {
  const Credit({required this.file, required this.title, required this.author, required this.license, required this.url});
  final String file;
  final String title;
  final String author;
  final String license;
  final String url;

  factory Credit.fromMap(Map<String, dynamic> m) {
    String pick(List<String> keys) => keys.map((k) => m[k]).whereType<String>().firstOrNull ?? '';
    final file = pick(['file', 'asset', 'path', 'local']);
    return Credit(
      // Foto base en Cloudinary (TintedPhoto traduce assets/img/x.jpg → agendalo/base/x).
      file: 'assets/img/${file.split('/').last}',
      title: pick(['title', 'name', 'description']),
      author: pick(['author', 'artist', 'creator']),
      license: pick(['license', 'licence', 'licenseShortName']),
      url: pick(['source', 'url', 'sourceUrl', 'page']),
    );
  }
}

final creditsProvider = FutureProvider<List<Credit>>((ref) async {
  final raw = jsonDecode(await rootBundle.loadString('assets/credits.json'));
  final list = raw is List ? raw : ((raw as Map)['images'] as List? ?? const []);
  return list.map((e) => Credit.fromMap(Map<String, dynamic>.from(e as Map))).toList();
});

/// Créditos de las fotos (Wikimedia Commons, licencias libres), como en el mockup.
class CreditsScreen extends ConsumerWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.au;
    return PageFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 24, children: [
        Text(
          'Las fotos provienen de Wikimedia Commons con licencias libres. Se muestran con un tinte dorado; '
          'el crédito de cada autor y su licencia están aquí.',
          style: TextStyle(color: c.muted),
        ).reveal(0),
        AsyncValueView<List<Credit>>(
          value: ref.watch(creditsProvider),
          isEmpty: (l) => l.isEmpty,
          onRetry: () => ref.invalidate(creditsProvider),
          data: (list) => GridCols(
            cols: Bp.of(context).pick(1, sm: 2, lg: 3, xl: 4),
            gap: 20,
            children: [
              for (final (i, cr) in list.indexed)
                AureaCard(
                  padding: EdgeInsets.zero,
                  clip: true,
                  hover: true,
                  onTap: cr.url.isEmpty ? null : () => launchUrl(Uri.parse(cr.url)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    AspectRatio(aspectRatio: 4 / 3, child: TintedPhoto(cr.file, semanticLabel: cr.title)),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                        Text(cr.title.isEmpty ? cr.file.split('/').last : cr.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(cr.author.isEmpty ? 'Autor desconocido' : cr.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.ink2)),
                        Row(children: [
                          StatusChip(cr.license.isEmpty ? 'Licencia libre' : cr.license, tone: Tone.gold, dot: false),
                          const Spacer(),
                          if (cr.url.isNotEmpty) AIcon(AI.link, size: 14, color: c.muted),
                        ]),
                      ]),
                    ),
                  ]),
                ).reveal(i + 1),
            ],
          ),
        ),
      ]),
    );
  }
}
