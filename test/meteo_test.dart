import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:tevisto/data/services/meteo_service.dart';

void main() {
  // Horas relativas a "ahora" para que el filtro de próximas 24 h no las
  // descarte.
  String horaIso(int incremento) {
    final ahora = DateTime.now();
    final h = DateTime(ahora.year, ahora.month, ahora.day, ahora.hour + incremento);
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${h.year}-${dos(h.month)}-${dos(h.day)}T${dos(h.hour)}:00';
  }

  final previsionJson = jsonEncode({
    'latitude': 40.4168,
    'longitude': -3.7038,
    'current': {
      'temperature_2m': 12.4,
      'apparent_temperature': 10.1,
      'precipitation': 0.3,
      'weather_code': 63,
      'wind_speed_10m': 18.2,
      'relative_humidity_2m': 76,
    },
    'daily': {
      'time': ['2026-11-29', '2026-11-30', '2026-12-01'],
      'temperature_2m_max': [15.0, 13.0, 11.0],
      'temperature_2m_min': [6.0, 5.0, 4.0],
      'precipitation_probability_max': [70, 40, 10],
      'weather_code': [63, 3, 0],
    },
    'hourly': {
      'time': [horaIso(0), horaIso(1), horaIso(2)],
      'temperature_2m': [11.0, 12.4, 13.0],
      'precipitation_probability': [60, 70, 50],
      'weather_code': [61, 63, 3],
    },
  });

  test('Parsea la previsión de Open-Meteo correctamente', () {
    final r = ResultadoMeteo.deJson(previsionJson);

    expect(r.actual.temperatura, 12.4);
    expect(r.actual.sensacion, 10.1);
    expect(r.actual.codigo, 63);
    expect(r.actual.humedad, 76);
    expect(r.dias.length, 3);
    expect(r.dias[0].tempMax, 15.0);
    expect(r.dias[0].probLluvia, 70);
    expect(r.horas.length, 3);
  });

  test('El JSON de caché permite recuperar la previsión completa', () {
    final original = ResultadoMeteo.deJson(previsionJson);
    final recuperado = ResultadoMeteo.deJson(original.aJson());

    expect(recuperado.actual.temperatura, original.actual.temperatura);
    expect(recuperado.dias.length, original.dias.length);
    expect(recuperado.dias[1].tempMin, original.dias[1].tempMin);
    expect(recuperado.horas.length, original.horas.length);
    expect(recuperado.lugar, original.lugar);
  });

  test('Descripciones en español de los códigos WMO', () {
    expect(MeteoService.descripcionCodigo(0), 'Despejado');
    expect(MeteoService.descripcionCodigo(63), 'Lluvia');
    expect(MeteoService.descripcionCodigo(95), 'Tormenta');
    expect(MeteoService.descripcionCodigo(999), 'Tiempo variable');
  });

  test('obtenerPrevision inyecta lugar y fecha de actualización', () async {
    final servicio = MeteoService(
      cliente: MockClient((request) async => http.Response(
            previsionJson,
            200,
            headers: {'content-type': 'application/json'},
          )),
    );

    final r = await servicio.obtenerPrevision(
      lugar: 'Madrid',
      latitud: 40.4168,
      longitud: -3.7038,
    );

    expect(r.lugar, 'Madrid');
    expect(r.actualizado.isBefore(DateTime.now().add(const Duration(seconds: 1))),
        isTrue);
    expect(r.dias, isNotEmpty);
  });

  test('buscarLugar interpreta el geocodificador', () async {
    final servicio = MeteoService(
      cliente: MockClient((request) async => http.Response(
            jsonEncode({
              'results': [
                {
                  'name': 'Sevilla',
                  'country': 'España',
                  'latitude': 37.3891,
                  'longitude': -5.9845,
                }
              ],
            }),
            200,
          )),
    );

    final lugares = await servicio.buscarLugar('Sevilla');
    expect(lugares.length, 1);
    expect(lugares.first.nombre, 'Sevilla');
    expect(lugares.first.pais, 'España');
    expect(lugares.first.latitud, closeTo(37.39, 0.01));
  });

  test('buscarLugar descarta consultas demasiado cortas', () async {
    final servicio = MeteoService(
      cliente: MockClient((request) async =>
          throw Exception('no debe llamarse con consultas cortas')),
    );
    expect(await servicio.buscarLugar('S'), isEmpty);
  });
}
