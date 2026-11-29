import 'dart:convert';

import 'package:http/http.dart' as http;

/// Lugar elegido como ubicación meteorológica.
class Ubicacion {
  const Ubicacion({
    required this.nombre,
    required this.pais,
    required this.latitud,
    required this.longitud,
  });

  final String nombre;
  final String pais;
  final double latitud;
  final double longitud;

  String get etiqueta =>
      pais.isEmpty ? nombre : '$nombre, $pais';

  factory Ubicacion.deJson(Map<String, dynamic> j) => Ubicacion(
        nombre: (j['nombre'] as String?) ?? 'Madrid',
        pais: (j['pais'] as String?) ?? '',
        latitud: (j['latitud'] as num?)?.toDouble() ?? 40.4168,
        longitud: (j['longitud'] as num?)?.toDouble() ?? -3.7038,
      );

  Map<String, dynamic> aJson() => {
        'nombre': nombre,
        'pais': pais,
        'latitud': latitud,
        'longitud': longitud,
      };
}

/// Estado meteorológico del momento actual.
class EstadoActualMeteo {
  const EstadoActualMeteo({
    required this.temperatura,
    required this.sensacion,
    required this.precipitacion,
    required this.viento,
    required this.humedad,
    required this.codigo,
  });

  final double temperatura;
  final double sensacion;
  final double precipitacion;
  final double viento;
  final int humedad;
  final int codigo;
}

/// Previsión para un día.
class DiaPrevisto {
  const DiaPrevisto({
    required this.fecha,
    required this.tempMax,
    required this.tempMin,
    required this.probLluvia,
    required this.codigo,
  });

  final DateTime fecha;
  final double tempMax;
  final double tempMin;
  final int probLluvia;
  final int codigo;
}

/// Previsión para una hora.
class HoraPrevista {
  const HoraPrevista({
    required this.hora,
    required this.temperatura,
    required this.probLluvia,
    required this.codigo,
  });

  final DateTime hora;
  final double temperatura;
  final int probLluvia;
  final int codigo;
}

/// Previsión completa descargada de Open-Meteo.
class ResultadoMeteo {
  const ResultadoMeteo({
    required this.lugar,
    required this.latitud,
    required this.longitud,
    required this.actualizado,
    required this.actual,
    required this.dias,
    required this.horas,
  });

  final String lugar;
  final double latitud;
  final double longitud;
  final DateTime actualizado;
  final EstadoActualMeteo actual;
  final List<DiaPrevisto> dias;
  final List<HoraPrevista> horas;

  factory ResultadoMeteo.deJson(String texto) {
    final j = jsonDecode(texto) as Map<String, dynamic>;
    final actual = (j['current'] ?? {}) as Map<String, dynamic>;
    final diario = (j['daily'] ?? {}) as Map<String, dynamic>;
    final horario = (j['hourly'] ?? {}) as Map<String, dynamic>;

    final dias = <DiaPrevisto>[];
    final fechas = (diario['time'] as List?)?.cast<String>() ?? const [];
    final maximos = (diario['temperature_2m_max'] as List?) ?? const [];
    final minimos = (diario['temperature_2m_min'] as List?) ?? const [];
    final lluviaDia = (diario['precipitation_probability_max'] as List?) ?? const [];
    final codigosDia = (diario['weather_code'] as List?) ?? const [];
    for (int i = 0; i < fechas.length; i++) {
      dias.add(DiaPrevisto(
        fecha: DateTime.tryParse(fechas[i]) ?? DateTime.now(),
        tempMax: _num(maximos, i, 0),
        tempMin: _num(minimos, i, 0),
        probLluvia: _num(lluviaDia, i, 0).round(),
        codigo: _num(codigosDia, i, 0).round(),
      ));
    }

    final horas = <HoraPrevista>[];
    final horasTexto = (horario['time'] as List?)?.cast<String>() ?? const [];
    final temps = (horario['temperature_2m'] as List?) ?? const [];
    final lluviaHora = (horario['precipitation_probability'] as List?) ?? const [];
    final codigosHora = (horario['weather_code'] as List?) ?? const [];
    final ahora = DateTime.now();
    for (int i = 0; i < horasTexto.length; i++) {
      final hora = DateTime.tryParse(horasTexto[i]);
      if (hora == null) continue;
      // Solo las próximas 24 horas.
      if (hora.isBefore(ahora.subtract(const Duration(hours: 1)))) continue;
      if (hora.isAfter(ahora.add(const Duration(hours: 24)))) break;
      horas.add(HoraPrevista(
        hora: hora,
        temperatura: _num(temps, i, 0),
        probLluvia: _num(lluviaHora, i, 0).round(),
        codigo: _num(codigosHora, i, 0).round(),
      ));
    }

    return ResultadoMeteo(
      lugar: (j['lugar'] as String?) ?? '',
      latitud: (j['latitude'] as num?)?.toDouble() ?? 0,
      longitud: (j['longitude'] as num?)?.toDouble() ?? 0,
      actualizado: DateTime.tryParse((j['actualizado'] as String?) ?? '') ??
          DateTime.now(),
      actual: EstadoActualMeteo(
        temperatura: _numValor(actual['temperature_2m']),
        sensacion: _numValor(actual['apparent_temperature']),
        precipitacion: _numValor(actual['precipitation']),
        viento: _numValor(actual['wind_speed_10m']),
        humedad: _numValor(actual['relative_humidity_2m']).round(),
        codigo: _numValor(actual['weather_code']).round(),
      ),
      dias: dias,
      horas: horas,
    );
  }

  static double _num(List lista, int i, double porDefecto) {
    if (i >= lista.length) return porDefecto;
    final v = lista[i];
    return v is num ? v.toDouble() : porDefecto;
  }

  /// Valor numérico suelto (para el bloque 'current').
  static double _numValor(Object? v, [double porDefecto = 0]) {
    if (v is num) return v.toDouble();
    return porDefecto;
  }

  String aJson() => jsonEncode({
        'lugar': lugar,
        'latitude': latitud,
        'longitude': longitud,
        'actualizado': actualizado.toIso8601String(),
        'current': {
          'temperature_2m': actual.temperatura,
          'apparent_temperature': actual.sensacion,
          'precipitation': actual.precipitacion,
          'wind_speed_10m': actual.viento,
          'relative_humidity_2m': actual.humedad,
          'weather_code': actual.codigo,
        },
        'daily': {
          'time': dias.map((d) => d.fecha.toIso8601String()).toList(),
          'temperature_2m_max': dias.map((d) => d.tempMax).toList(),
          'temperature_2m_min': dias.map((d) => d.tempMin).toList(),
          'precipitation_probability_max':
              dias.map((d) => d.probLluvia).toList(),
          'weather_code': dias.map((d) => d.codigo).toList(),
        },
        'hourly': {
          'time': horas.map((h) => h.hora.toIso8601String()).toList(),
          'temperature_2m': horas.map((h) => h.temperatura).toList(),
          'precipitation_probability': horas.map((h) => h.probLluvia).toList(),
          'weather_code': horas.map((h) => h.codigo).toList(),
        },
      });
}

/// Cliente de la API gratuita Open-Meteo (sin clave API).
class MeteoService {
  MeteoService({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  static const _geo = 'https://geocoding-api.open-meteo.com/v1/search';
  static const _prevision = 'https://api.open-meteo.com/v1/forecast';
  static const _timeout = Duration(seconds: 15);

  /// Busca localidades por nombre usando el geocodificador de Open-Meteo.
  Future<List<Ubicacion>> buscarLugar(String consulta) async {
    final texto = consulta.trim();
    if (texto.length < 2) return const [];
    final url = Uri.parse(
        '$_geo?name=${Uri.encodeComponent(texto)}&count=5&language=es&format=json');
    final respuesta = await _cliente.get(url).timeout(_timeout);
    if (respuesta.statusCode != 200) return const [];
    final datos = jsonDecode(respuesta.body) as Map<String, dynamic>;
    final resultados = (datos['results'] as List?) ?? const [];
    return resultados.map((r) {
      r as Map<String, dynamic>;
      return Ubicacion(
        nombre: (r['name'] as String?) ?? '',
        pais: (r['country'] as String?) ?? '',
        latitud: (r['latitude'] as num?)?.toDouble() ?? 0,
        longitud: (r['longitude'] as num?)?.toDouble() ?? 0,
      );
    }).toList();
  }

  /// Descarga la previsión para una ubicación.
  Future<ResultadoMeteo> obtenerPrevision({
    required String lugar,
    required double latitud,
    required double longitud,
  }) async {
    final url = Uri.parse('$_prevision'
        '?latitude=$latitud&longitude=$longitud'
        '&current=temperature_2m,apparent_temperature,precipitation,'
        'weather_code,wind_speed_10m,relative_humidity_2m'
        '&hourly=temperature_2m,precipitation_probability,weather_code'
        '&daily=temperature_2m_max,temperature_2m_min,'
        'precipitation_probability_max,weather_code'
        '&timezone=auto&forecast_days=7');

    final respuesta = await _cliente.get(url).timeout(_timeout);
    if (respuesta.statusCode != 200) {
      throw Exception('Open-Meteo respondió ${respuesta.statusCode}');
    }
    final resultado =
        ResultadoMeteo.deJson(_anadirMetadatos(respuesta.body, lugar, latitud, longitud));
    return resultado;
  }

  /// Inserta lugar/lat/lon/actualizado en el JSON crudo antes de guardarlo.
  String _anadirMetadatos(
      String cuerpo, String lugar, double lat, double lon) {
    final j = jsonDecode(cuerpo) as Map<String, dynamic>;
    j['lugar'] = lugar;
    j['latitude'] = lat;
    j['longitude'] = lon;
    j['actualizado'] = DateTime.now().toIso8601String();
    return jsonEncode(j);
  }

  /// Descripción en español del código meteorológico WMO.
  static String descripcionCodigo(int codigo) => switch (codigo) {
        0 => 'Despejado',
        1 => 'Mayormente despejado',
        2 => 'Parcialmente nublado',
        3 => 'Nublado',
        45 || 48 => 'Niebla',
        51 || 53 || 55 => 'Llovizna',
        56 || 57 => 'Llovizna helada',
        61 => 'Lluvia ligera',
        63 => 'Lluvia',
        65 => 'Lluvia fuerte',
        66 || 67 => 'Lluvia helada',
        71 => 'Nieve ligera',
        73 => 'Nieve',
        75 => 'Nieve intensa',
        77 => 'Granos de nieve',
        80 || 81 || 82 => 'Chubascos',
        85 || 86 => 'Chubascos de nieve',
        95 => 'Tormenta',
        96 || 99 => 'Tormenta con granizo',
        _ => 'Tiempo variable',
      };

  /// Icono sugerido para el código meteorológico.
  static String? iconoCodigo(int codigo) => switch (codigo) {
        0 || 1 => 'wb_sunny',
        2 => 'partly_cloudy',
        3 => 'cloud',
        45 || 48 => 'foggy',
        51 || 53 || 55 || 56 || 57 => 'water_drop',
        61 || 63 || 65 || 66 || 67 => 'rainy',
        71 || 73 || 75 || 77 || 85 || 86 => 'ac_unit',
        80 || 81 || 82 => 'rainy',
        95 || 96 || 99 => 'thunderstorm',
        _ => 'cloud',
      };
}
