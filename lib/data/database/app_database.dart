import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/enums.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Base de datos local SQLite (Drift) del armario.
///
/// Funciona igual en Android y en Windows; no requiere conexión.
@DriftDatabase(tables: [Items, Outfits, OutfitItems, Ajustes, MeteoCache])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_abrir());

  /// Constructor para pruebas: recibe un ejecutor en memoria.
  AppDatabase.paraPruebas(super.ejecutor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
      );

  static LazyDatabase _abrir() {
    return LazyDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      final archivo = File(p.join(dir.path, 'tevisto.db'));
      return NativeDatabase.createInBackground(archivo);
    });
  }
}
