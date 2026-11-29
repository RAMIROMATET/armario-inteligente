import 'package:material_ui/material_ui.dart';

/// Utilidades de color: conversión hex ↔ Color y paleta base para elegir.
Color colorDeHex(String hex) {
  final limpio = hex.replaceAll('#', '').trim();
  if (limpio.length == 6) {
    final valor = int.tryParse('FF$limpio', radix: 16);
    if (valor != null) return Color(valor);
  }
  if (limpio.length == 8) {
    final valor = int.tryParse(limpio, radix: 16);
    if (valor != null) return Color(valor);
  }
  return const Color(0xFF9E9E9E); // gris por defecto
}

/// Convierte un Color en '#RRGGBB'.
String hexDeColor(Color c) {
  final argb = c.toARGB32();
  final rgb = argb & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// Divide la lista de colores secundarios '#AABBCC,#DDEEFF'.
List<Color> coloresSecundariosDe(String csv) => csv
    .split(',')
    .where((h) => h.trim().isNotEmpty)
    .map(colorDeHex)
    .toList();

/// Paleta de colores con nombre para elegir en las fichas.
const paletaBase = <(String nombre, int valor)>[
  ('Negro', 0xFF1C1C1C),
  ('Gris', 0xFF9E9E9E),
  ('Gris oscuro', 0xFF616161),
  ('Blanco', 0xFFFAFAFA),
  ('Beige', 0xFFE6D5B8),
  ('Marrón', 0xFF795548),
  ('Azul marino', 0xFF1A2A5E),
  ('Azul', 0xFF1976D2),
  ('Azul claro', 0xFF81D4FA),
  ('Turquesa', 0xFF009688),
  ('Verde', 0xFF43A047),
  ('Verde oliva', 0xFF827717),
  ('Amarillo', 0xFFFDD835),
  ('Naranja', 0xFFFB8C00),
  ('Coral', 0xFFFF6F61),
  ('Rojo', 0xFFD32F2F),
  ('Burdeos', 0xFF8E2433),
  ('Rosa', 0xFFF48FB1),
  ('Lila', 0xFFB39DDB),
  ('Morado', 0xFF6A1B9A),
  ('Dorado', 0xFFC9A227),
  ('Plateado', 0xFFC0C0C0),
];

Color colorDePaleta(int valor) => Color(valor | 0xFF000000);

/// Componentes HSL de un color (h 0-360, s y l 0-1).
(double h, double s, double l) hslDeColor(Color c) {
  final r = ((c.toARGB32() >> 16) & 0xFF) / 255;
  final g = ((c.toARGB32() >> 8) & 0xFF) / 255;
  final b = (c.toARGB32() & 0xFF) / 255;
  final maximo = [r, g, b].reduce((a, b) => a > b ? a : b);
  final minimo = [r, g, b].reduce((a, b) => a < b ? a : b);
  final d = maximo - minimo;
  final l = (maximo + minimo) / 2;
  if (d == 0) return (0, 0, l);
  final s = l > 0.5 ? d / (2 - maximo - minimo) : d / (maximo + minimo);
  double h;
  if (maximo == r) {
    h = ((g - b) / d + (g < b ? 6 : 0)) * 60;
  } else if (maximo == g) {
    h = ((b - r) / d + 2) * 60;
  } else {
    h = ((r - g) / d + 4) * 60;
  }
  return (h, s, l);
}

/// Un color es neutro si tiene poca saturación o es muy claro/oscuro.
bool esColorNeutro(Color c) {
  final (h, s, l) = hslDeColor(c);
  return s < 0.15 || l < 0.12 || l > 0.9;
}

/// Puntuación de compatibilidad entre dos colores de prendas.
///
/// Positivo: combinan bien. Negativo: chocan.
double puntuacionArmoniaColor(Color a, Color b) {
  final neutroA = esColorNeutro(a);
  final neutroB = esColorNeutro(b);

  if (neutroA && neutroB) return 2; // dos neutros: seguro
  if (neutroA || neutroB) return 3; // neutro + color: clásico que funciona

  final (hueA, _, _) = hslDeColor(a);
  final (hueB, _, _) = hslDeColor(b);
  var diff = (hueA - hueB).abs();
  if (diff > 180) diff = 360 - diff;

  if (diff < 20) return 5; // monocromo: elegante
  if (diff <= 45) return 4; // análogos: armónico
  if (diff <= 90) return 1; // aceptable
  if (diff <= 150) return 3; // contraste vivo, puede funcionar
  if (diff <= 170) return 4; // complementarios: llamativo pero correcto
  return -25; // casi opuestos exactos: riesgo de choque
}

/// Bonifica pantalón oscuro con parte superior más clara (combinación
/// clásica).
double bonificacionContrasteVertical(Color superior, Color inferior) {
  final (_, _, lSup) = hslDeColor(superior);
  final (_, _, lInf) = hslDeColor(inferior);
  return lSup > lInf + 0.15 ? 3 : 0;
}

/// Intenta convertir un nombre de color en español ('azul marino') en un
/// Color de la paleta base. Devuelve null si no encuentra coincidencia.
Color? colorDeNombre(String nombre) {
  final limpio = nombre.trim().toLowerCase();
  if (limpio.isEmpty) return null;
  for (final (nombrePaleta, valor) in paletaBase) {
    final clave = nombrePaleta.toLowerCase();
    if (limpio == clave || limpio.contains(clave)) {
      return colorDePaleta(valor);
    }
  }
  return null;
}
