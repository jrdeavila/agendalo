import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'cloudinary.dart' show UploadException;

/// Selector de archivos nativo + subida sin firma a Cloudinary (multipart con FormData).
Future<String?> pickAndUpload({
  required String cloudName,
  required String preset,
  required String folder,
  required int maxBytes,
}) async {
  final file = await _pickFile();
  if (file == null) return null;
  if (!const ['image/jpeg', 'image/png', 'image/webp'].contains(file.type)) {
    throw const UploadException('Elige una imagen JPG, PNG o WebP.');
  }
  if (file.size > maxBytes) {
    throw UploadException('La imagen pesa más de ${maxBytes ~/ (1024 * 1024)} MB.');
  }

  final form = web.FormData()
    ..append('file', file)
    ..append('upload_preset', preset.toJS)
    ..append('folder', folder.toJS);

  final web.Response res;
  try {
    res = await web.window
        .fetch('https://api.cloudinary.com/v1_1/$cloudName/image/upload'.toJS, web.RequestInit(method: 'POST', body: form))
        .toDart;
  } catch (_) {
    throw const UploadException('Sin conexión: no se pudo subir la imagen.');
  }
  final body = jsonDecode((await res.text().toDart).toDart);
  if (!res.ok) {
    final msg = body is Map && body['error'] is Map ? body['error']['message'] : null;
    throw UploadException('Cloudinary rechazó la imagen${msg == null ? '' : ': $msg'}.');
  }
  return (body as Map)['secure_url'] as String;
}

Future<web.File?> _pickFile() {
  final done = Completer<web.File?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/jpeg,image/png,image/webp';
  input.addEventListener(
    'change',
    ((web.Event _) {
      if (!done.isCompleted) done.complete(input.files?.item(0));
    }).toJS,
  );
  // 'cancel' existe en navegadores actuales; en los viejos el Future simplemente no se completa.
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!done.isCompleted) done.complete(null);
    }).toJS,
  );
  input.click();
  return done.future;
}
