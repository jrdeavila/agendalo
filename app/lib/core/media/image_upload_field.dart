import 'package:flutter/material.dart';

import '../ui/ui.dart';
import 'cloudinary.dart';

/// Miniatura + "Subir foto" / "Quitar". Sube a Cloudinary y entrega la `secure_url`.
class ImageUploadField extends StatefulWidget {
  const ImageUploadField({
    super.key,
    required this.value,
    required this.folder,
    required this.onChanged,
    this.circle = false,
    this.size = 76,
    this.placeholderName,
    this.hint,
  });

  final String? value;
  final String folder;
  final ValueChanged<String?> onChanged;

  /// Vista previa redonda (foto de persona) o cuadrada (servicio, logo).
  final bool circle;
  final double size;

  /// Para el avatar con iniciales cuando no hay foto.
  final String? placeholderName;
  final String? hint;

  @override
  State<ImageUploadField> createState() => _ImageUploadFieldState();
}

class _ImageUploadFieldState extends State<ImageUploadField> {
  bool _busy = false;
  String? _error;

  Future<void> _upload() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final url = await pickAndUploadImage(folder: widget.folder);
      if (url != null) widget.onChanged(url);
    } on UploadException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'No se pudo subir la imagen. Intenta de nuevo.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final v = widget.value;
    final has = v != null && v.isNotEmpty;
    final preview = widget.circle
        ? PersonAvatar(widget.placeholderName ?? '', photo: v, size: widget.size, ring: has)
        : SizedBox(
            width: widget.size,
            height: widget.size,
            child: has
                ? TintedPhoto(v, radius: 12, zoomOnHover: false)
                : DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.lineStrong),
                    ),
                    child: Center(child: AIcon(AI.camera, size: 24, color: c.muted)),
                  ),
          );

    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Stack(alignment: Alignment.center, children: [
        preview,
        if (_busy)
          Container(
            width: widget.size,
            height: widget.size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.surface.withValues(alpha: .7),
              shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: widget.circle ? null : BorderRadius.circular(12),
            ),
            child: const GoldSpinner(size: 22),
          ),
      ]),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            AureaButton(
              small: true,
              icon: AI.camera,
              label: _busy ? 'Subiendo…' : (has ? 'Cambiar foto' : 'Subir foto'),
              onPressed: _busy ? null : _upload,
            ),
            if (has && !_busy)
              AureaButton(small: true, kind: ButtonKind.ghost, icon: AI.close, label: 'Quitar', onPressed: () => widget.onChanged(null)),
          ]),
          const SizedBox(height: 6),
          Text(
            _error ?? widget.hint ?? 'JPG, PNG o WebP · máx. 5 MB',
            style: TextStyle(fontSize: 12, color: _error != null ? c.bad : c.muted),
          ),
        ]),
      ),
    ]);
  }
}
