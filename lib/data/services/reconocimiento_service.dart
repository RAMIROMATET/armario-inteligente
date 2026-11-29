import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/models/enums.dart';

/// Configuración del servicio de reconocimiento con IA.
///
/// La clave API la introduce el usuario en Ajustes y se guarda SOLO en la
/// base de datos local del dispositivo: nunca va dentro del código de la
/// aplicación. El punto de acceso es configurable, por lo que se puede
/// cambiar de proveedor (OpenAI, Azure, Ollama local…) sin tocar código.
class ConfigIA {
  const ConfigIA({
    this.activado = false,
    this.endpoint = 'https://api.openai.com/v1/chat/completions',
    this.modelo = 'gpt-4o-mini',
    this.clave = '',
  });

  final bool activado;
  final String endpoint;
  final String modelo;
  final String clave;

  bool get valida =>
      activado &&
      endpoint.startsWith('http') &&
      modelo.trim().isNotEmpty &&
      clave.trim().isNotEmpty;

  ConfigIA copyWith({
    bool? activado,
    String? endpoint,
    String? modelo,
    String? clave,
  }) =>
      ConfigIA(
        activado: activado ?? this.activado,
        endpoint: endpoint ?? this.endpoint,
        modelo: modelo ?? this.modelo,
        clave: clave ?? this.clave,
      );

  factory ConfigIA.deJson(Map<String, dynamic> j) => ConfigIA(
        activado: j['activado'] == true,
        endpoint: (j['endpoint'] as String?) ?? '',
        modelo: (j['modelo'] as String?) ?? '',
        clave: (j['clave'] as String?) ?? '',
      );

  Map<String, dynamic> aJson() => {
        'activado': activado,
        'endpoint': endpoint,
        'modelo': modelo,
        'clave': clave,
      };
}

/// Sugerencia de clasificación para una fotografía.
///
/// Los campos que no se pudieron identificar con confianza quedan a null:
/// la aplicación nunca inventa información.
class SugerenciaReconocimiento {
  Categoria? categoria;
  String? subcategoria;
  String? colorPrincipalNombre;
  List<String> coloresSecundariosNombres = [];
  Estilo? estilo;
  int? formalidad;
  Set<Estacion> estaciones = {};
  double? tempMin;
  double? tempMax;
  String? material;
  double confianza = 0;
}

/// Servicio de reconocimiento de prendas mediante un modelo de visión
/// compatible con la API de chat (OpenAI y similares).
class ReconocimientoIA {
  ReconocimientoIA({http.Client? cliente})
      : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  static const _timeout = Duration(seconds: 45);

  /// Umbral mínimo de confianza para aceptar una sugerencia.
  static const double confianzaMinima = 0.6;

  Future<SugerenciaReconocimiento?> analizar({
    required String rutaFoto,
    required ConfigIA config,
    String? nombrePista,
  }) async {
    if (!config.valida) return null;
    try {
      final bytes = await File(rutaFoto).readAsBytes();
      final base64 = base64Encode(bytes);

      final cuerpo = <String, dynamic>{
        'model': config.modelo,
        'temperature': 0.1,
        'max_tokens': 500,
        'messages': [
          {'role': 'system', 'content': _promptSistema},
          {
            'role': 'user',
            'content': [
              {
                'type': 'text',
                'text':
                    'Identifica esta prenda del armario personal.'
                    '${nombrePista != null && nombrePista.trim().isNotEmpty ? ' Pista de nombre: ${nombrePista.trim()}.' : ''}'
                    ' Responde solo con el JSON pedido.',
              },
              {
                'type': 'image_url',
                'image_url': {'url': 'data:image/jpeg;base64,$base64'},
              },
            ],
          },
        ],
      };

      final respuesta = await _cliente
          .post(
            Uri.parse(config.endpoint),
            headers: {
              'Authorization': 'Bearer ${config.clave}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(cuerpo),
          )
          .timeout(_timeout);

      if (respuesta.statusCode != 200) return null;
      final datos = jsonDecode(respuesta.body) as Map<String, dynamic>;
      final contenido =
          (datos['choices'] as List?)?.firstOrNull?['message']?['content']
              as String?;
      if (contenido == null) return null;
      return interpretarRespuesta(contenido);
    } catch (_) {
      return null;
    }
  }

  /// Interpreta la respuesta del modelo: extrae el JSON (aunque venga con
  /// cercas de código) y lo convierte en una sugerencia.
  SugerenciaReconocimiento? interpretarRespuesta(String contenido) {
    var texto = contenido.trim();
    final inicio = texto.indexOf('{');
    final fin = texto.lastIndexOf('}');
    if (inicio < 0 || fin <= inicio) return null;
    texto = texto.substring(inicio, fin + 1);

    final Map<String, dynamic> j;
    try {
      j = jsonDecode(texto) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }

    final confianza = (j['confianza'] as num?)?.toDouble() ?? 0;
    if (confianza < confianzaMinima) return null;

    final s = SugerenciaReconocimiento()
      ..confianza = confianza
      ..categoria = _categoriaDe(j['categoria'] as String?)
      ..subcategoria = _texto(j['subcategoria'])
      ..colorPrincipalNombre = _texto(j['color_principal'])
      ..coloresSecundariosNombres = _listaTextos(j['colores_secundarios'])
      ..estilo = _estiloDe(j['estilo'] as String?)
      ..formalidad = _formalidadDe(j['formalidad'])
      ..estaciones = _estacionesDe(j['estaciones'])
      ..tempMin = _numero(j['temp_min'])
      ..tempMax = _numero(j['temp_max'])
      ..material = _texto(j['material']);
    return s;
  }

  String? _texto(Object? v) {
    if (v is! String) return null;
    final t = v.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  List<String> _listaTextos(Object? v) {
    if (v is! List) return const [];
    return v
        .map(_texto)
        .whereType<String>()
        .toList(growable: false);
  }

  double? _numero(Object? v) => v is num ? v.toDouble() : null;

  int? _formalidadDe(Object? v) {
    final n = v is num ? v.toInt() : int.tryParse('$v');
    if (n == null) return null;
    return n.clamp(1, 5);
  }

  Categoria? _categoriaDe(String? nombre) {
    if (nombre == null) return null;
    final limpio = nombre.trim().toLowerCase();
    for (final c in Categoria.values) {
      if (c.etiqueta.toLowerCase() == limpio) return c;
    }
    for (final c in Categoria.values) {
      if (limpio.contains(c.etiqueta.toLowerCase())) return c;
    }
    return null;
  }

  Estilo? _estiloDe(String? nombre) {
    if (nombre == null) return null;
    final limpio = nombre.trim().toLowerCase();
    for (final e in Estilo.values) {
      if (e.etiqueta.toLowerCase() == limpio) return e;
    }
    return null;
  }

  Set<Estacion> _estacionesDe(Object? v) {
    if (v is! List) return {};
    final resultado = <Estacion>{};
    for (final item in v) {
      if (item is! String) continue;
      final limpio = _normalizar(item);
      for (final e in Estacion.values) {
        final etiqueta = _normalizar(e.etiqueta);
        if (etiqueta == limpio || limpio.contains(etiqueta)) {
          resultado.add(e);
        }
      }
    }
    return resultado;
  }

  /// Quita acentos y la eñe para comparar nombres sin distinción.
  String _normalizar(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ñ', 'n');

  static const String _promptSistema =
      'Eres un asistente experto en moda. Analiza la fotografía de una '
      'prenda y responde ÚNICAMENTE con un objeto JSON válido, sin texto '
      'adicional, con esta estructura exacta:\n'
      '{"categoria": "una de: Camisetas, Camisas, Polos, Jerseys, Sudaderas, '
      'Chaquetas, Abrigos, Pantalones, Bermudas, Ropa deportiva, Calzado, '
      'Relojes, Cinturones, Gorras, Bufandas, Guantes, Gafas, '
      'Otros complementos",\n'
      '"subcategoria": "descripción breve en español, ej: manga corta",\n'
      '"color_principal": "nombre del color en español",\n'
      '"colores_secundarios": ["nombres de colores en español"],\n'
      '"estilo": "uno de: Casual, Formal, Deportivo, Callejero, Clásico",\n'
      '"formalidad": número de 1 a 5,\n'
      '"estaciones": ["Primavera","Verano","Otono","Invierno"],\n'
      '"temp_min": número en grados centígrados,\n'
      '"temp_max": número en grados centígrados,\n'
      '"material": "material o cadena vacía",\n'
      '"confianza": número entre 0 y 1}\n'
      'Si no puedes identificar algo con seguridad, usa null o una lista '
      'vacía y baja la confianza. Nunca inventes datos.';
}
