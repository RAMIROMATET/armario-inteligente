import '../database/app_database.dart';
import '../services/meteo_service.dart';

/// Caché local de la última previsión descargada.
///
/// Si no hay conexión se usa esta copia y se avisa al usuario de que no
/// está actualizada. Nunca se inventan datos meteorológicos.
class MeteoRepository {
  MeteoRepository(this._db);

  final AppDatabase _db;
  static const _clave = 'actual';

  Future<RegistroMeteo?> leer() {
    return (_db.select(_db.meteoCache)
          ..where((t) => t.clave.equals(_clave)))
        .getSingleOrNull();
  }

  Future<void> guardar(ResultadoMeteo resultado) async {
    await _db.into(_db.meteoCache).insertOnConflictUpdate(
          MeteoCacheCompanion.insert(
            clave: _clave,
            datos: resultado.aJson(),
            actualizado: resultado.actualizado,
            latitud: resultado.latitud,
            longitud: resultado.longitud,
            lugar: resultado.lugar,
          ),
        );
  }
}
