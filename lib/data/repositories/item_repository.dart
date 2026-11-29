import 'package:drift/drift.dart';

import '../../domain/models/enums.dart';
import '../database/app_database.dart';

/// Acceso a datos de prendas: altas, bajas, cambios y consultas.
class ItemRepository {
  ItemRepository(this._db);

  final AppDatabase _db;

  /// Observa las prendas aplicando filtros opcionales.
  Stream<List<Prenda>> verPrendas({
    Categoria? categoria,
    Disponibilidad? disponibilidad,
    String? texto,
    Estacion? estacion,
  }) {
    final consulta = _db.select(_db.items);
    final condiciones = <Expression<bool>>[];

    if (categoria != null) {
      condiciones.add(_db.items.categoria.equalsValue(categoria));
    }
    if (disponibilidad != null) {
      condiciones.add(_db.items.disponibilidad.equalsValue(disponibilidad));
    }
    if (texto != null && texto.trim().isNotEmpty) {
      condiciones.add(_db.items.nombre.like('%${texto.trim()}%'));
    }
    if (estacion != null) {
      final bit = 1 << estacion.index;
      condiciones.add(
        _db.items.estaciones.bitwiseAnd(Constant(bit)).equals(bit),
      );
    }
    if (condiciones.isNotEmpty) {
      consulta.where((t) => Expression.and(condiciones));
    }
    consulta.orderBy([(t) => OrderingTerm.desc(t.fechaAlta)]);
    return consulta.watch();
  }

  /// Número total de prendas registradas.
  Future<int> contar() async {
    final total = countAll();
    final consulta = _db.selectOnly(_db.items)..addColumns([total]);
    final fila = await consulta.getSingle();
    return fila.read(total) ?? 0;
  }

  /// Observa en tiempo real cuántas prendas hay registradas.
  Stream<int> verConteo() {
    final total = countAll();
    final consulta = _db.selectOnly(_db.items)..addColumns([total]);
    return consulta.watchSingle().map((fila) => fila.read(total) ?? 0);
  }

  Future<Prenda?> prendaPorId(int id) {
    return (_db.select(_db.items)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// Todas las prendas disponibles ahora mismo (para el motor de outfits).
  Future<List<Prenda>> disponibles() {
    return (_db.select(_db.items)
          ..where((t) =>
              t.disponibilidad.equalsValue(Disponibilidad.disponible)))
        .get();
  }

  Future<Prenda> insertar(ItemsCompanion datos) async {
    final id = await _db.into(_db.items).insert(datos);
    return (await prendaPorId(id))!;
  }

  Future<bool> actualizar(Prenda prenda) => _db.update(_db.items).replace(prenda);

  Future<int> eliminar(int id) {
    return (_db.delete(_db.items)..where((t) => t.id.equals(id))).go();
  }

  /// Cambia la disponibilidad (en uso, lavándose, no disponible…).
  Future<void> cambiarDisponibilidad(int id, Disponibilidad d) async {
    await (_db.update(_db.items)..where((t) => t.id.equals(id))).write(
      ItemsCompanion(disponibilidad: Value(d)),
    );
  }

  /// Marca las prendas como usadas: incrementa el contador y fija la fecha.
  Future<void> registrarUso(List<int> ids, DateTime cuando) async {
    if (ids.isEmpty) return;
    final marcadores = List.filled(ids.length, '?').join(', ');
    await _db.customUpdate(
      'UPDATE items SET veces_usado = veces_usado + 1, ultimo_uso = ? '
      'WHERE id IN ($marcadores)',
      variables: [Variable(cuando), ...ids.map(Variable.new)],
    );
  }
}
