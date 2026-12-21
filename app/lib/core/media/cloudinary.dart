/// Imágenes en Cloudinary: URLs con transformación y subida directa desde el navegador.
///
/// Cloud name y preset son públicos (el preset es sin firma y está limitado por carpeta,
/// formato y tamaño). El API secret solo vive en `.env` para `make cloudinary-setup`.
library;

import 'upload_stub.dart' if (dart.library.js_interop) 'upload_web.dart' as impl;

const cloudinaryCloudName = 'yfyo77ma';
const cloudinaryUploadPreset = 'agendalo_unsigned';

/// Fotos base del producto (login, tablero, galería de servicios), subidas por el script.
const cloudinaryBaseFolder = 'agendalo/base';
const maxUploadBytes = 5 * 1024 * 1024;

const _uploadMarker = '/image/upload/';
String get _cloudPrefix => 'https://res.cloudinary.com/$cloudinaryCloudName';

/// Id de Cloudinary de una foto base: `baseImage('svc-corte')` → `agendalo/base/svc-corte`.
String baseImage(String name) => '$cloudinaryBaseFolder/$name';

/// Normaliza lo que haya en Firestore a algo que Cloudinary entienda:
/// - `assets/img/svc-corte.jpg` (datos viejos) → `agendalo/base/svc-corte`
/// - URL de este cloud → la ruta después de `/image/upload/` (con su versión)
/// - id (`agendalo/...`) → igual
/// Devuelve null si no es de Cloudinary (URL externa) o está vacío.
String? cloudinaryPath(String? src) {
  if (src == null || src.isEmpty) return null;
  if (src.startsWith('assets/img/')) {
    final name = src.split('/').last;
    final dot = name.lastIndexOf('.');
    return baseImage(dot > 0 ? name.substring(0, dot) : name);
  }
  if (src.startsWith('http')) {
    final i = src.indexOf(_uploadMarker);
    if (!src.startsWith('$_cloudPrefix/') || i < 0) return null;
    return src.substring(i + _uploadMarker.length);
  }
  return src;
}

/// URL lista para mostrar: `f_auto,q_auto` y recorte al tamaño pedido (en píxeles físicos,
/// redondeado a múltiplos de 100 para aprovechar la caché del CDN).
/// `crop: 'c_fit'` para logos (no recorta, cabe en el cuadro).
String cloudinaryUrl(String src, {double? width, double? height, String crop = 'c_fill'}) {
  final path = cloudinaryPath(src);
  if (path == null) return src;
  int? px(double? v) => v == null || !v.isFinite || v <= 0 ? null : ((v / 100).ceil() * 100).clamp(100, 2400);
  final w = px(width), h = px(height);
  final t = ['f_auto', 'q_auto', if (w != null || h != null) ...[crop, if (crop == 'c_fill') 'g_auto'], if (w != null) 'w_$w', if (h != null) 'h_$h'];
  return '$_cloudPrefix$_uploadMarker${t.join(',')}/$path';
}

/// Carpetas de subida por negocio.
String uploadFolder(String bizId, String kind) => 'agendalo/uploads/$bizId/$kind';

class UploadException implements Exception {
  const UploadException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Abre el selector de archivos y sube la imagen. Devuelve la `secure_url`, o null si se canceló.
Future<String?> pickAndUploadImage({required String folder}) => impl.pickAndUpload(
      cloudName: cloudinaryCloudName,
      preset: cloudinaryUploadPreset,
      folder: folder,
      maxBytes: maxUploadBytes,
    );
