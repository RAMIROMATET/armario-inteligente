import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tevisto/data/database/app_database.dart';
import 'package:tevisto/data/services/backup_service.dart';
import 'package:tevisto/domain/models/enums.dart';

void main() {
  late AppDatabase db;
  late CopiaSeguridadService servicio;
  late Directory temporal;

  setUp(() async {
    db = AppDatabase.paraPruebas(NativeDatabase.memory());
    temporal = await Directory.systemTemp.createTemp('tevisto_backup');
    servicio = CopiaSeguridadService(
      db,
      destinoExportacion: temporal,
      baseFotos: temporal,
    );
  });

  tearDown(() async {
    await db.close();
    if (temporal.existsSync()) await temporal.delete(recursive: true);
  });

  test('Exporta y restaura una copia completa con prendas y outfits',
      () async {
    // 1. Datos originales: dos prendas y un outfit aceptado.
    final camiseta = await db.into(db.items).insert(
          ItemsCompanion.insert(
            nombre: 'Camiseta azul',
            categoria: Categoria.camisetas,
            colorPrincipal: '#1565C0',
            fotoPath: const Value(null),
            thumbPath: const Value(null),
          ),
        );
    final pantalon = await db.into(db.items).insert(
          ItemsCompanion.insert(
            nombre: 'Pantalón beige',
            categoria: Categoria.pantalones,
            colorPrincipal: '#E6D5B8',
            fotoPath: const Value(null),
            thumbPath: const Value(null),
          ),
        );
    final conjuntoId = await db.into(db.outfits).insert(
          OutfitsCompanion.insert(
            fecha: DateTime(2026, 11, 29, 10),
            aceptado: const Value(true),
            ocasion: const Value(Ocasion.normal),
            tempReal: const Value(14.5),
            condicion: const Value('Parcialmente nublado'),
          ),
        );
    await db.into(db.outfitItems).insert(OutfitItemsCompanion.insert(
          conjuntoId: conjuntoId,
          prendaId: camiseta,
          rol: Rol.parteSuperior,
        ));
    await db.into(db.outfitItems).insert(OutfitItemsCompanion.insert(
          conjuntoId: conjuntoId,
          prendaId: pantalon,
          rol: Rol.parteInferior,
        ));
    await db.into(db.ajustes).insertOnConflictUpdate(
          AjustesCompanion.insert(clave: 'dias_sin_repetir', valor: '45'),
        );

    // 2. Exportar.
    final rutaZip = await servicio.exportar();
    expect(File(rutaZip).existsSync(), isTrue);
    expect(rutaZip.startsWith(temporal.path), isTrue);

    // 3. Vaciar la base de datos (simula otro dispositivo).
    await db.customStatement('DELETE FROM outfit_items');
    await db.customStatement('DELETE FROM outfits');
    await db.customStatement('DELETE FROM items');
    await db.customStatement('DELETE FROM ajustes');
    expect(await db.select(db.items).get(), isEmpty);

    // 4. Restaurar.
    final resultado = await servicio.restaurar(rutaZip);
    expect(resultado.prendas, 2);
    expect(resultado.conjuntos, 1);

    final prendas = await db.select(db.items).get();
    expect(prendas.length, 2);
    expect(prendas.map((p) => p.nombre), contains('Camiseta azul'));
    expect(prendas.first.categoria, isA<Categoria>());

    final conjuntos = await db.select(db.outfits).get();
    expect(conjuntos.length, 1);
    expect(conjuntos.first.tempReal, 14.5);
    expect(conjuntos.first.condicion, 'Parcialmente nublado');

    final items = await db.select(db.outfitItems).get();
    expect(items.length, 2);

    final ajustes = await db.select(db.ajustes).get();
    expect(ajustes.any((a) => a.clave == 'dias_sin_repetir'), isTrue);
  });

  test('Rechaza un ZIP que no es una copia de TEVISTO', () async {
    final falso = File('${temporal.path}${Platform.pathSeparator}falso.zip');
    await falso.writeAsBytes([1, 2, 3, 4]);

    expect(
      () => servicio.restaurar(falso.path),
      throwsA(isA<FormatException>()),
    );
  });
}
