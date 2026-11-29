import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tevisto/data/database/app_database.dart';
import 'package:tevisto/data/repositories/ajustes_repository.dart';
import 'package:tevisto/data/repositories/item_repository.dart';
import 'package:tevisto/data/repositories/outfit_repository.dart';
import 'package:tevisto/domain/models/enums.dart';

void main() {
  late AppDatabase db;
  late ItemRepository items;
  late OutfitRepository outfits;
  late AjustesRepository ajustes;

  setUp(() {
    db = AppDatabase.paraPruebas(NativeDatabase.memory());
    items = ItemRepository(db);
    outfits = OutfitRepository(db);
    ajustes = AjustesRepository(db);
  });

  tearDown(() async => db.close());

  ItemsCompanion camisetaAzul() => ItemsCompanion.insert(
        nombre: 'Camiseta azul',
        categoria: Categoria.camisetas,
        colorPrincipal: '#1565C0',
      );

  test('Inserta una prenda con valores por defecto correctos', () async {
    final p = await items.insertar(camisetaAzul());
    expect(p.id, greaterThan(0));
    expect(p.estaciones, Estacion.values.toSet());
    expect(p.disponibilidad, Disponibilidad.disponible);
    expect(p.vecesUsado, 0);
    expect(p.ultimoUso, isNull);
    expect(p.formalidad, 2);
  });

  test('Filtra por categoría y texto', () async {
    await items.insertar(camisetaAzul());
    await items.insertar(ItemsCompanion.insert(
      nombre: 'Pantalón gris',
      categoria: Categoria.pantalones,
      colorPrincipal: '#616161',
    ));
    await items.insertar(ItemsCompanion.insert(
      nombre: 'Camiseta roja',
      categoria: Categoria.camisetas,
      colorPrincipal: '#D32F2F',
    ));

    final camisetas =
        await items.verPrendas(categoria: Categoria.camisetas).first;
    expect(camisetas.length, 2);

    final busqueda = await items.verPrendas(texto: 'roja').first;
    expect(busqueda.length, 1);
    expect(busqueda.first.nombre, 'Camiseta roja');

    expect(await items.contar(), 3);
  });

  test('La máscara de estaciones guarda y recupera varias estaciones',
      () async {
    final p = await items.insertar(ItemsCompanion.insert(
      nombre: 'Camisa de entretiempo',
      categoria: Categoria.camisas,
      colorPrincipal: '#FAFAFA',
      estaciones: Value({Estacion.primavera, Estacion.verano, Estacion.otono}),
    ));
    expect(p.estaciones, {Estacion.primavera, Estacion.verano, Estacion.otono});

    final filtradas = await items.verPrendas(estacion: Estacion.invierno).first;
    expect(filtradas, isEmpty);
  });

  test('registrarUso incrementa contador y fija último uso', () async {
    final a = await items.insertar(camisetaAzul());
    final b = await items.insertar(camisetaAzul());
    final cuando = DateTime(2026, 11, 28, 9);

    await items.registrarUso([a.id, b.id], cuando);
    final p = await items.prendaPorId(a.id);
    expect(p!.vecesUsado, 1);
    expect(p.ultimoUso, cuando);

    await items.registrarUso([a.id], cuando);
    expect((await items.prendaPorId(a.id))!.vecesUsado, 2);
  });

  test('Cambiar disponibilidad actualiza la ficha', () async {
    final p = await items.insertar(camisetaAzul());
    await items.cambiarDisponibilidad(p.id, Disponibilidad.lavandose);
    final actualizada = await items.prendaPorId(p.id);
    expect(actualizada!.disponibilidad, Disponibilidad.lavandose);
  });

  test('Crea un conjunto, lo acepta y detecta combinaciones iguales',
      () async {
    final top = await items.insertar(camisetaAzul());
    final pantalon = await items.insertar(ItemsCompanion.insert(
      nombre: 'Pantalón beige',
      categoria: Categoria.pantalones,
      colorPrincipal: '#E6D5B8',
    ));
    final zapatos = await items.insertar(ItemsCompanion.insert(
      nombre: 'Zapatillas blancas',
      categoria: Categoria.calzado,
      colorPrincipal: '#FAFAFA',
    ));

    final conjuntoId = await outfits.crear(
      fecha: DateTime(2026, 11, 28),
      planificado: false,
      ocasion: Ocasion.normal,
      prendasPorRol: {
        Rol.parteSuperior: [top.id],
        Rol.parteInferior: [pantalon.id],
        Rol.calzado: [zapatos.id],
      },
    );

    await outfits.aceptar(conjuntoId, cuando: DateTime(2026, 11, 28, 10));

    final historial = await outfits.verHistorial().first;
    expect(historial.length, 1);
    expect(historial.first.porRol[Rol.parteSuperior]!.first.id, top.id);
    expect(historial.first.idsPrendas, {top.id, pantalon.id, zapatos.id});

    // Uso registrado en las prendas.
    expect((await items.prendaPorId(top.id))!.vecesUsado, 1);
    expect((await items.prendaPorId(top.id))!.ultimoUso, DateTime(2026, 11, 28, 10));

    // Combinación exacta detectada dentro de 60 días.
    final iguales = await outfits.combinacionesIguales(
      {top.id, pantalon.id, zapatos.id},
      60,
    );
    expect(iguales.length, 1);

    // Una combinación distinta no se considera repetida.
    final otras = await outfits.combinacionesIguales({top.id, pantalon.id}, 60);
    expect(otras, isEmpty);

    expect(await outfits.contarDistintos(), 1);
  });

  test('Planifica un conjunto y aparece en planificados', () async {
    final top = await items.insertar(camisetaAzul());
    final id = await outfits.crear(
      fecha: DateTime(2026, 12, 10),
      planificado: true,
      ocasion: Ocasion.paseo,
      prendasPorRol: {
        Rol.parteSuperior: [top.id],
      },
    );

    final plan = await outfits.verPlanificados().first;
    expect(plan.length, 1);
    expect(plan.first.conjunto.id, id);

    // Aceptar un plan lo mueve al historial.
    await outfits.aceptar(id, cuando: DateTime(2026, 12, 10, 9));
    expect((await outfits.verPlanificados().first), isEmpty);
    expect((await outfits.verHistorial().first).length, 1);
  });

  test('Ajustes: días sin repetir por defecto 60 y editable', () async {
    expect(await ajustes.diasSinRepetir(), 60);
    await ajustes.setDiasSinRepetir(30);
    expect(await ajustes.diasSinRepetir(), 30);
  });
}
