import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:tevisto/data/services/reconocimiento_service.dart';
import 'package:tevisto/domain/models/enums.dart';

void main() {
  final jsonValido = '''
  {
    "categoria": "Camisas",
    "subcategoria": "manga larga",
    "color_principal": "azul marino",
    "colores_secundarios": ["blanco"],
    "estilo": "Formal",
    "formalidad": 4,
    "estaciones": ["Primavera", "Otono"],
    "temp_min": 10,
    "temp_max": 28,
    "material": "algodón",
    "confianza": 0.9
  }
  ''';

  String respuestaDe(String contenido) => jsonEncode({
        'choices': [
          {
            'message': {'content': contenido},
          }
        ],
      });

  ReconocimientoIA servicioCon(String cuerpo) => ReconocimientoIA(
        cliente: MockClient((request) async =>
            http.Response(cuerpo, 200, headers: {
              'content-type': 'application/json',
            })),
      );

  test('Interpreta una respuesta JSON completa', () {
    final s = servicioCon(respuestaDe(jsonValido))
        .interpretarRespuesta(jsonValido);

    expect(s, isNotNull);
    expect(s!.categoria, Categoria.camisas);
    expect(s.subcategoria, 'manga larga');
    expect(s.colorPrincipalNombre, 'azul marino');
    expect(s.coloresSecundariosNombres, ['blanco']);
    expect(s.estilo, Estilo.formal);
    expect(s.formalidad, 4);
    expect(s.estaciones, {Estacion.primavera, Estacion.otono});
    expect(s.tempMin, 10);
    expect(s.tempMax, 28);
    expect(s.material, 'algodón');
    expect(s.confianza, 0.9);
  });

  test('Acepta JSON dentro de cercas de código markdown', () {
    final conCercas = '```json\n$jsonValido\n```';
    final s = servicioCon(respuestaDe(conCercas))
        .interpretarRespuesta(conCercas);
    expect(s, isNotNull);
    expect(s!.categoria, Categoria.camisas);
  });

  test('Rechaza respuestas con baja confianza (no inventa datos)', () {
    final baja = jsonValido.replaceAll('"confianza": 0.9', '"confianza": 0.3');
    final s = servicioCon(respuestaDe(baja)).interpretarRespuesta(baja);
    expect(s, isNull);
  });

  test('Rechaza texto sin JSON válido', () {
    final s = servicioCon(respuestaDe('Lo siento, no lo sé'))
        .interpretarRespuesta('Lo siento, no lo sé');
    expect(s, isNull);
  });

  test('analizar devuelve null si el endpoint falla', () async {
    final servicio = ReconocimientoIA(
      cliente: MockClient((request) async => http.Response('No', 401)),
    );
    final config = const ConfigIA(
      activado: true,
      endpoint: 'https://ejemplo.test/v1/chat/completions',
      modelo: 'prueba',
      clave: 'clave',
    );
    final s = await servicio.analizar(
      rutaFoto: 'no_existe.jpg',
      config: config,
    );
    expect(s, isNull);
  });

  test('ConfigIA.valida exige activado, endpoint, modelo y clave', () {
    expect(const ConfigIA().valida, isFalse);
    expect(
      const ConfigIA(
        activado: true,
        endpoint: '',
        modelo: 'm',
        clave: 'c',
      ).valida,
      isFalse,
    );
    expect(
      const ConfigIA(
        activado: true,
        endpoint: 'https://x.test',
        modelo: 'm',
        clave: 'c',
      ).valida,
      isTrue,
    );
  });
}
