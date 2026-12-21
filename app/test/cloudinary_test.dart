import 'package:agendalo/core/media/cloudinary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cloud = 'https://res.cloudinary.com/$cloudinaryCloudName/image/upload';

  test('rutas viejas de assets se mapean a la carpeta base', () {
    expect(cloudinaryPath('assets/img/svc-corte.jpg'), 'agendalo/base/svc-corte');
    expect(cloudinaryPath('agendalo/base/hero-tools'), 'agendalo/base/hero-tools');
  });

  test('URL de este cloud se reduce a su ruta (con versión); URL externa o vacía → null', () {
    expect(cloudinaryPath('$cloud/v1712/agendalo/uploads/b1/services/abc.jpg'), 'v1712/agendalo/uploads/b1/services/abc.jpg');
    expect(cloudinaryPath('https://otro.com/foto.jpg'), isNull);
    expect(cloudinaryPath(''), isNull);
    expect(cloudinaryPath(null), isNull);
  });

  test('cloudinaryUrl agrega f_auto,q_auto y recorta en múltiplos de 100', () {
    expect(cloudinaryUrl('assets/img/svc-corte.jpg'), '$cloud/f_auto,q_auto/agendalo/base/svc-corte');
    expect(
      cloudinaryUrl('agendalo/base/svc-corte', width: 151, height: 98),
      '$cloud/f_auto,q_auto,c_fill,g_auto,w_200,h_100/agendalo/base/svc-corte',
    );
    expect(cloudinaryUrl('agendalo/base/x', width: 80, crop: 'c_fit'), '$cloud/f_auto,q_auto,c_fit,w_100/agendalo/base/x');
    expect(cloudinaryUrl('agendalo/base/x', width: double.infinity), '$cloud/f_auto,q_auto/agendalo/base/x');
  });

  test('URLs externas pasan sin cambios', () {
    expect(cloudinaryUrl('https://otro.com/foto.jpg', width: 300), 'https://otro.com/foto.jpg');
  });
}
