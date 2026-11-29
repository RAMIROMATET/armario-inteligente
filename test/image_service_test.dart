import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:tevisto/data/services/image_service.dart';

void main() {
  late Directory temporal;
  late ImageService servicio;

  setUp(() async {
    temporal = await Directory.systemTemp.createTemp('tevisto_img');
    servicio = ImageService(directorioBase: temporal);
  });

  tearDown(() async {
    if (temporal.existsSync()) await temporal.delete(recursive: true);
  });

  /// Crea una imagen roja de prueba y devuelve su ruta.
  Future<String> crearImagenRoja(int ancho, int alto) async {
    final imagen = img.Image(width: ancho, height: alto);
    for (int y = 0; y < alto; y++) {
      for (int x = 0; x < ancho; x++) {
        imagen.setPixelRgb(x, y, 200, 30, 30);
      }
    }
    final ruta =
        '${temporal.path}${Platform.pathSeparator}origen.png';
    await File(ruta).writeAsBytes(img.encodePng(imagen));
    return ruta;
  }

  test('preparar optimiza la imagen y crea la miniatura', () async {
    final origen = await crearImagenRoja(2000, 1500);

    final r = await servicio.preparar(origen, nombre: 'Camiseta Roja');

    expect(File(r.foto).existsSync(), isTrue);
    expect(File(r.miniatura).existsSync(), isTrue);

    final optimizada = img.decodeImage(await File(r.foto).readAsBytes());
    expect(optimizada, isNotNull);
    expect(
      (optimizada!.width <= 1024 && optimizada.height <= 1024),
      isTrue,
    );

    final mini = img.decodeImage(await File(r.miniatura).readAsBytes());
    expect(mini!.width, lessThanOrEqualTo(256));
  });

  test('analizarColores detecta el rojo como color dominante', () async {
    final origen = await crearImagenRoja(200, 200);
    final analisis = servicio.analizarColores(
      await File(origen).readAsBytes(),
    );

    final hex = analisis.principal.replaceAll('#', '');
    final rojo = int.parse(hex.substring(0, 2), radix: 16);
    final verde = int.parse(hex.substring(2, 4), radix: 16);
    final azul = int.parse(hex.substring(4, 6), radix: 16);

    expect(rojo, greaterThan(150));
    expect(rojo, greaterThan(verde + 60));
    expect(rojo, greaterThan(azul + 60));
    expect(analisis.secundarios, isEmpty);
  });

  test('borrar elimina los archivos', () async {
    final origen = await crearImagenRoja(100, 100);
    final r = await servicio.preparar(origen);

    await servicio.borrar(r.foto, r.miniatura);

    expect(File(r.foto).existsSync(), isFalse);
    expect(File(r.miniatura).existsSync(), isFalse);
  });
}
