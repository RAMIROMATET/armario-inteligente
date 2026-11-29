import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/enums.dart';
import '../database/app_database.dart';

/// Resultado de una restauración.
class ResultadoRestauracion {
  const ResultadoRestauracion({
    required this.prendas,
    required this.conjuntos,
  });

  final int prendas;
  final int conjuntos;
}

/// Exporta e importa todo el armario (fichas, outfits, ajustes y
/// fotografías) en un único archivo ZIP.
///
/// El mismo archivo sirve para mover el inventario entre Windows y Android.
class CopiaSeguridadService {
  CopiaSeguridadService(this._db, {this.destinoExportacion, this.baseFotos});

  final AppDatabase _db;

  /// Carpeta donde guardar los ZIP (para pruebas). Si es nula se elige
  /// según la plataforma.
  final Directory? destinoExportacion;

  /// Carpeta base para las fotografías restauradas (para pruebas).
  final Directory? baseFotos;

  static const _versionFormato = 1;

  /// Exporta todo y devuelve la ruta del archivo generado.
  Future<String> exportar() async {
    final prendas = await _db.select(_db.items).get();
    final conjuntos = await _db.select(_db.outfits).get();
    final items = await _db.select(_db.outfitItems).get();
    final ajustes = await _db.select(_db.ajustes).get();

    final datos = <String, dynamic>{
      'app': 'tevisto',
      'version': _versionFormato,
      'exportado': DateTime.now().toIso8601String(),
      'prendas': prendas.map(_prendaAJson).toList(),
      'conjuntos': [
        for (final c in conjuntos)
          {
            'outfit': _conjuntoAJson(c),
            'items': items
                .where((i) => i.conjuntoId == c.id)
                .map(_itemConjuntoAJson)
                .toList(),
          },
      ],
      'ajustes': [
        for (final a in ajustes) {'clave': a.clave, 'valor': a.valor},
      ],
    };

    final archivo = Archive();
    archivo.addFile(ArchiveFile.string(
        'copia_tevisto.json', jsonEncode(datos)));

    // Fotografías y miniaturas.
    final vistos = <String>{};
    for (final prenda in prendas) {
      for (final ruta in [prenda.fotoPath, prenda.thumbPath]) {
        if (ruta == null || !vistos.add(ruta)) continue;
        try {
          final f = File(ruta);
          if (!f.existsSync()) continue;
          archivo.addFile(ArchiveFile.bytes(
              'fotos/${p.basename(ruta)}', f.readAsBytesSync()));
        } catch (_) {
          // Si una foto falla, el resto de la copia sigue siendo válida.
        }
      }
    }

    final zip = ZipEncoder().encodeBytes(archivo);

    final destino = await _carpetaDestino();
    final ahora = DateTime.now();
    String dos(int n) => n.toString().padLeft(2, '0');
    final nombre =
        'copia_tevisto_${ahora.year}${dos(ahora.month)}${dos(ahora.day)}_'
        '${dos(ahora.hour)}${dos(ahora.minute)}.zip';
    final ruta = p.join(destino, nombre);
    await File(ruta).writeAsBytes(zip);
    return ruta;
  }

  /// Restaura una copia de seguridad, sustituyendo los datos actuales.
  ///
  /// Devuelve el número de prendas y conjuntos restaurados.
  Future<ResultadoRestauracion> restaurar(String rutaZip) async {
    final bytes = await File(rutaZip).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    final entradaJson = archive.files
        .where((f) => f.name == 'copia_tevisto.json')
        .firstOrNull;
    if (entradaJson == null) {
      throw const FormatException(
          'El archivo no parece una copia de TEVISTO.');
    }
    final datos =
        jsonDecode(utf8.decode(entradaJson.content)) as Map<String, dynamic>;
    if (datos['app'] != 'tevisto') {
      throw const FormatException('Formato de copia no reconocido.');
    }

    // Extraer las fotografías a la carpeta local.
    final carpetaFotos = await _carpetaFotosLocal();
    final nuevasRutas = <String, String>{};
    for (final f in archive.files) {
      if (f.isFile && f.name.startsWith('fotos/')) {
        final destino = p.join(carpetaFotos, p.basename(f.name));
        await File(destino).writeAsBytes(f.content);
        nuevasRutas[f.name] = destino;
      }
    }

    final listaPrendas = (datos['prendas'] as List?) ?? const [];
    final listaConjuntos = (datos['conjuntos'] as List?) ?? const [];
    final listaAjustes = (datos['ajustes'] as List?) ?? const [];

    await _db.transaction(() async {
      // Vaciar tablas (el orden evita romper las referencias lógicas).
      await _db.customStatement('DELETE FROM outfit_items');
      await _db.customStatement('DELETE FROM outfits');
      await _db.customStatement('DELETE FROM items');
      await _db.customStatement('DELETE FROM ajustes');

      for (final j in listaPrendas) {
        final mapa = j as Map<String, dynamic>;
        final fotoNueva = _rutaRestaurada(mapa['fotoPath'], nuevasRutas);
        final thumbNueva = _rutaRestaurada(mapa['thumbPath'], nuevasRutas);
        await _db.into(_db.items).insert(ItemsCompanion.insert(
              id: Value(mapa['id'] as int),
              nombre: mapa['nombre'] as String? ?? 'Prenda',
              categoria: _categoriaDe(mapa['categoria']),
              subcategoria: Value(mapa['subcategoria'] as String? ?? ''),
              colorPrincipal: mapa['colorPrincipal'] as String? ?? '#9E9E9E',
              coloresSecundarios:
                  Value(mapa['coloresSecundarios'] as String? ?? ''),
              estaciones: Value(_estacionesDe(mapa['estaciones'])),
              tempMin: Value(_double(mapa['tempMin'])),
              tempMax: Value(_double(mapa['tempMax'])),
              estilo: Value(_estiloDe(mapa['estilo'])),
              formalidad: Value((mapa['formalidad'] as num?)?.toInt() ?? 2),
              material: Value(mapa['material'] as String?),
              disponibilidad:
                  Value(_disponibilidadDe(mapa['disponibilidad'])),
              fotoPath: Value(fotoNueva),
              thumbPath: Value(thumbNueva),
              fechaAlta:
                  Value(DateTime.tryParse(mapa['fechaAlta'] ?? '') ?? DateTime.now()),
              vecesUsado: Value((mapa['vecesUsado'] as num?)?.toInt() ?? 0),
              ultimoUso: Value(_fecha(mapa['ultimoUso'])),
            ));
      }

      for (final c in listaConjuntos) {
        final mapa = c as Map<String, dynamic>;
        final outfit = (mapa['outfit'] ?? {}) as Map<String, dynamic>;
        final conjuntoId = (outfit['id'] as num?)?.toInt() ?? 0;
        await _db.into(_db.outfits).insert(OutfitsCompanion.insert(
              id: Value(conjuntoId),
              fecha: DateTime.tryParse(outfit['fecha'] ?? '') ?? DateTime.now(),
              aceptado: Value(outfit['aceptado'] == true),
              planificado: Value(outfit['planificado'] == true),
              ocasion: Value(_ocasionDe(outfit['ocasion'])),
              tempReal: Value(_double(outfit['tempReal'])),
              sensacion: Value(_double(outfit['sensacion'])),
              condicion: Value(outfit['condicion'] as String? ?? ''),
              nota: Value(outfit['nota'] as String? ?? ''),
            ));
        for (final i in (mapa['items'] as List?) ?? const []) {
          final m = i as Map<String, dynamic>;
          await _db.into(_db.outfitItems).insert(OutfitItemsCompanion.insert(
                conjuntoId: conjuntoId,
                prendaId: (m['prendaId'] as num?)?.toInt() ?? 0,
                rol: _rolDe(m['rol']),
              ));
        }
      }

      for (final a in listaAjustes) {
        final m = a as Map<String, dynamic>;
        await _db.into(_db.ajustes).insertOnConflictUpdate(
              AjustesCompanion.insert(
                clave: m['clave'] as String? ?? '',
                valor: m['valor'] as String? ?? '',
              ),
            );
      }
    });

    return ResultadoRestauracion(
      prendas: listaPrendas.length,
      conjuntos: listaConjuntos.length,
    );
  }

  // ------------------------------ Helpers ---------------------------------

  Future<String> _carpetaDestino() async {
    if (destinoExportacion != null) {
      if (!destinoExportacion!.existsSync()) {
        await destinoExportacion!.create(recursive: true);
      }
      return destinoExportacion!.path;
    }
    if (Platform.isWindows) {
      try {
        final descargas = await getDownloadsDirectory();
        if (descargas != null) return descargas.path;
      } catch (_) {}
    }
    if (Platform.isAndroid) {
      try {
        final externo = await getExternalStorageDirectory();
        if (externo != null) return externo.path;
      } catch (_) {}
    }
    try {
      return (await getApplicationSupportDirectory()).path;
    } catch (_) {
      return Directory.systemTemp.path;
    }
  }

  Future<String> _carpetaFotosLocal() async {
    if (baseFotos != null) {
      final carpeta = Directory(p.join(baseFotos!.path, 'fotos'));
      if (!carpeta.existsSync()) await carpeta.create(recursive: true);
      return carpeta.path;
    }
    final base = await getApplicationSupportDirectory();
    final carpeta = Directory(p.join(base.path, 'fotos'));
    if (!carpeta.existsSync()) await carpeta.create(recursive: true);
    return carpeta.path;
  }

  String? _rutaRestaurada(Object? original, Map<String, String> mapa) {
    if (original is! String || original.isEmpty) return null;
    final clave = 'fotos/${p.basename(original)}';
    return mapa[clave];
  }

  Map<String, dynamic> _prendaAJson(Prenda p) => {
        'id': p.id,
        'nombre': p.nombre,
        'categoria': p.categoria.index,
        'subcategoria': p.subcategoria,
        'colorPrincipal': p.colorPrincipal,
        'coloresSecundarios': p.coloresSecundarios,
        'estaciones': p.estaciones.map((e) => e.index).toList(),
        'tempMin': p.tempMin,
        'tempMax': p.tempMax,
        'estilo': p.estilo.index,
        'formalidad': p.formalidad,
        'material': p.material,
        'disponibilidad': p.disponibilidad.index,
        'fotoPath': p.fotoPath,
        'thumbPath': p.thumbPath,
        'fechaAlta': p.fechaAlta.toIso8601String(),
        'vecesUsado': p.vecesUsado,
        'ultimoUso': p.ultimoUso?.toIso8601String(),
      };

  Map<String, dynamic> _conjuntoAJson(Conjunto c) => {
        'id': c.id,
        'fecha': c.fecha.toIso8601String(),
        'aceptado': c.aceptado,
        'planificado': c.planificado,
        'ocasion': c.ocasion.index,
        'tempReal': c.tempReal,
        'sensacion': c.sensacion,
        'condicion': c.condicion,
        'nota': c.nota,
      };

  Map<String, dynamic> _itemConjuntoAJson(ItemDeConjunto i) => {
        'prendaId': i.prendaId,
        'rol': i.rol.index,
      };

  DateTime? _fecha(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;

  double? _double(Object? v) => v is num ? v.toDouble() : null;

  Categoria _categoriaDe(Object? v) {
    final i = (v as num?)?.toInt() ?? 0;
    return i >= 0 && i < Categoria.values.length
        ? Categoria.values[i]
        : Categoria.otrosComplementos;
  }

  Estilo _estiloDe(Object? v) {
    final i = (v as num?)?.toInt() ?? 0;
    return i >= 0 && i < Estilo.values.length
        ? Estilo.values[i]
        : Estilo.casual;
  }

  Disponibilidad _disponibilidadDe(Object? v) {
    final i = (v as num?)?.toInt() ?? 0;
    return i >= 0 && i < Disponibilidad.values.length
        ? Disponibilidad.values[i]
        : Disponibilidad.disponible;
  }

  Ocasion _ocasionDe(Object? v) {
    final i = (v as num?)?.toInt() ?? 0;
    return i >= 0 && i < Ocasion.values.length
        ? Ocasion.values[i]
        : Ocasion.normal;
  }

  Rol _rolDe(Object? v) {
    final i = (v as num?)?.toInt() ?? 0;
    return i >= 0 && i < Rol.values.length ? Rol.values[i] : Rol.complemento;
  }

  Set<Estacion> _estacionesDe(Object? v) {
    if (v is! List) return Estacion.values.toSet();
    return {
      for (final e in v)
        if (((e as num?)?.toInt() ?? -1) >= 0 &&
            (e as num).toInt() < Estacion.values.length)
          Estacion.values[e.toInt()],
    };
  }
}
