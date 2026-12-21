/// Fuera del navegador (tests en la VM) no hay selector de archivos.
Future<String?> pickAndUpload({
  required String cloudName,
  required String preset,
  required String folder,
  required int maxBytes,
}) async =>
    throw UnsupportedError('La subida de imágenes solo funciona en web');
