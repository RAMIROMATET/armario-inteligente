import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/utils/colores.dart';

/// Resultado del análisis de colores de una fotografía.
typedef AnalisisColores = ({String principal, List<String> secundarios});

/// Optimiza, guarda y analiza las fotografías del armario.
///
/// - Redimensiona a un máximo de 1024 px y guarda en JPEG de calidad 85,
///   de modo que 1.000 fotografías no ocupen demasiado espacio.
/// - Genera una miniatura de 256 px para las cuadrículas.
/// - Analiza los colores dominantes localmente, sin enviar nada a Internet.
class ImageService {
  ImageService({this.directorioBase});

  /// Directorio base opcional (para pruebas). Si es nulo se resuelve con
  /// path_provider.
  final Directory? directorioBase;

  static const int _maxLado = 1024;
  static const int _maxLadoMiniatura = 256;

  Future<Directory> _carpetaFotos() async {
    final base =
        directorioBase ?? await getApplicationSupportDirectory();
    final carpeta = Directory(p.join(base.path, 'fotos'));
    if (!carpeta.existsSync()) {
      await carpeta.create(recursive: true);
    }
    return carpeta;
  }

  /// Prepara una fotografía: la optimiza, crea su miniatura y devuelve las
  /// rutas resultantes.
  Future<({String foto, String miniatura})> preparar(
    String origen, {
    String? nombre,
  }) async {
    final carpeta = await _carpetaFotos();
    final marca = DateTime.now().microsecondsSinceEpoch;
    final prefijo = (nombre == null || nombre.trim().isEmpty)
        ? 'prenda'
        : _nombreSeguro(nombre);

    final bytes = await File(origen).readAsBytes();
    final imagen = img.decodeImage(bytes);
    if (imagen == null) {
      throw const FormatException('No se pudo leer la imagen.');
    }

    final optimizada = _redimensionar(imagen, _maxLado);
    final miniatura = _redimensionar(imagen, _maxLadoMiniatura);

    final rutaFoto = p.join(carpeta.path, '${prefijo}_$marca.jpg');
    final rutaMini = p.join(carpeta.path, '${prefijo}_$marca thumb.jpg');

    await File(rutaFoto).writeAsBytes(img.encodeJpg(optimizada, quality: 85));
    await File(rutaMini).writeAsBytes(img.encodeJpg(miniatura, quality: 80));

    return (foto: rutaFoto, miniatura: rutaMini);
  }

  /// Analiza los colores dominantes de los bytes de una imagen.
  AnalisisColores analizarColores(Uint8List bytes) {
    final imagen = img.decodeImage(bytes);
    if (imagen == null) {
      return (principal: '#9E9E9E', secundarios: const <String>[]);
    }
    final muestra = img.copyResize(
      imagen,
      width: 48,
      height: 48,
      interpolation: img.Interpolation.average,
    );

    // Contadores por "cubo" de color (tono o niveles de gris).
    final conteo = <String, List<int>>{}; // clave → [n, r, g, b]
    for (int y = 0; y < muestra.height; y++) {
      for (int x = 0; x < muestra.width; x++) {
        final px = muestra.getPixel(x, y);
        final r = px.r.toInt();
        final g = px.g.toInt();
        final b = px.b.toInt();
        final clave = _cubioDeColor(r, g, b);
        final acumulado = conteo.putIfAbsent(clave, () => [0, 0, 0, 0]);
        acumulado[0]++;
        acumulado[1] += r;
        acumulado[2] += g;
        acumulado[3] += b;
      }
    }

    final orden = conteo.entries.toList()
      ..sort((a, b) => b.value[0].compareTo(a.value[0]));
    if (orden.isEmpty) {
      return (principal: '#9E9E9E', secundarios: const <String>[]);
    }

    String hexDe(List<int> acumulado) {
      final n = math.max(1, acumulado[0]);
      final r = (acumulado[1] / n).round().clamp(0, 255);
      final g = (acumulado[2] / n).round().clamp(0, 255);
      final b = (acumulado[3] / n).round().clamp(0, 255);
      return hexDeColor(Color.fromARGB(255, r, g, b));
    }

    final principal = hexDe(orden.first.value);
    final maximo = orden.first.value[0];
    final secundarios = <String>[];
    for (final entrada in orden.skip(1)) {
      if (entrada.value[0] < maximo * 0.2) break;
      final hex = hexDe(entrada.value);
      if (hex == principal) continue;
      secundarios.add(hex);
      if (secundarios.length >= 2) break;
    }
    return (principal: principal, secundarios: secundarios);
  }

  Future<AnalisisColores?> analizarColoresArchivo(String ruta) async {
    try {
      final bytes = await File(ruta).readAsBytes();
      return analizarColores(bytes);
    } catch (_) {
      return null;
    }
  }

  /// Borra la fotografía y la miniatura si existen.
  Future<void> borrar(String? foto, String? miniatura) async {
    for (final ruta in [foto, miniatura]) {
      if (ruta == null) continue;
      try {
        final f = File(ruta);
        if (f.existsSync()) await f.delete();
      } catch (_) {
        // Ignorar: no es crítico si no se puede borrar.
      }
    }
  }

  img.Image _redimensionar(img.Image imagen, int maxLado) {
    final mayor = math.max(imagen.width, imagen.height);
    if (mayor <= maxLado) return imagen;
    final factor = maxLado / mayor;
    return img.copyResize(
      imagen,
      width: (imagen.width * factor).round(),
      height: (imagen.height * factor).round(),
      interpolation: img.Interpolation.average,
    );
  }

  String _cubioDeColor(int r, int g, int b) {
    final (h, s, v) = _hsv(r, g, b);
    if (s < 0.15) {
      if (v < 0.2) return 'negro';
      if (v > 0.85) return 'blanco';
      return 'gris';
    }
    return 'h${(h / 15).floor()}';
  }

  (double, double, double) _hsv(int r, int g, int b) {
    final mx = math.max(r, math.max(g, b));
    final mn = math.min(r, math.min(g, b));
    final d = mx - mn;
    final v = mx / 255;
    final s = mx == 0 ? 0.0 : d / mx;
    double h;
    if (d == 0) {
      h = 0;
    } else if (mx == r) {
      h = 60 * (((g - b) / d) % 6);
    } else if (mx == g) {
      h = 60 * (((b - r) / d) + 2);
    } else {
      h = 60 * (((r - g) / d) + 4);
    }
    if (h < 0) h += 360;
    return (h, s, v);
  }

  String _nombreSeguro(String nombre) {
    final limpio = nombre
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    return limpio.length > 40 ? limpio.substring(0, 40) : limpio;
  }
}
