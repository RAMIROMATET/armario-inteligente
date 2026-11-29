import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/meteo_repository.dart';
import '../data/services/meteo_service.dart';
import 'app_providers.dart';

/// Antigüedad a partir de la cual la previsión se considera obsoleta.
const _duracionCache = Duration(minutes: 45);

final meteoRepoProvider =
    Provider<MeteoRepository>((ref) => MeteoRepository(ref.watch(baseDatosProvider)));

final meteoServiceProvider =
    Provider<MeteoService>((ref) => MeteoService());

/// Ubicación meteorológica guardada (por defecto, Madrid).
final ubicacionProvider =
    AsyncNotifierProvider<UbicacionNotificador, Ubicacion>(
        UbicacionNotificador.new);

class UbicacionNotificador extends AsyncNotifier<Ubicacion> {
  @override
  Future<Ubicacion> build() async {
    final ajustes = ref.watch(ajustesRepoProvider);
    final json = await ajustes.leerJson('ubicacion');
    if (json == null) {
      return const Ubicacion(
        nombre: 'Madrid',
        pais: 'España',
        latitud: 40.4168,
        longitud: -3.7038,
      );
    }
    return Ubicacion.deJson(json);
  }

  Future<void> guardar(Ubicacion ubicacion) async {
    await ref
        .read(ajustesRepoProvider)
        .guardarJson('ubicacion', ubicacion.aJson());
    state = AsyncData(ubicacion);
  }

  Future<List<Ubicacion>> buscar(String texto) =>
      ref.read(meteoServiceProvider).buscarLugar(texto);
}

/// Estado de la previsión para la interfaz.
class EstadoMeteo {
  const EstadoMeteo({this.datos, this.obsoleta = false, this.error});

  final ResultadoMeteo? datos;

  /// Verdadero cuando se muestran datos guardados por falta de conexión.
  final bool obsoleta;
  final String? error;

  static const vacio = EstadoMeteo();
}

/// Previsión meteorológica: primero muestra la caché y después intenta
/// actualizarla; si no hay conexión avisa de que los datos son antiguos.
final previsionProvider =
    AsyncNotifierProvider<PrevisionNotificador, EstadoMeteo>(
        PrevisionNotificador.new);

class PrevisionNotificador extends AsyncNotifier<EstadoMeteo> {
  @override
  Future<EstadoMeteo> build() async {
    final ubicacion = await ref.watch(ubicacionProvider.future);
    final cache = await ref.read(meteoRepoProvider).leer();

    ResultadoMeteo? datosCache;
    if (cache != null) {
      try {
        datosCache = ResultadoMeteo.deJson(cache.datos);
      } catch (_) {
        datosCache = null;
      }
    }

    if (datosCache == null) {
      // Sin caché: descargar ahora (o fallar con mensaje claro).
      return _descargar(ubicacion);
    }

    final antigua =
        DateTime.now().difference(datosCache.actualizado) > _duracionCache;

    // Con caché: mostrarla al instante y refrescar en segundo plano.
    Future(() => refrescar());
    return EstadoMeteo(datos: datosCache, obsoleta: antigua);
  }

  Future<EstadoMeteo> _descargar(Ubicacion ubicacion) async {
    try {
      final servicio = ref.read(meteoServiceProvider);
      final resultado = await servicio.obtenerPrevision(
        lugar: ubicacion.nombre,
        latitud: ubicacion.latitud,
        longitud: ubicacion.longitud,
      );
      await ref.read(meteoRepoProvider).guardar(resultado);
      return EstadoMeteo(datos: resultado, obsoleta: false);
    } catch (e) {
      return const EstadoMeteo(
        error: 'Sin conexión y sin datos guardados. '
            'Conéctate y pulsa actualizar.',
      );
    }
  }

  /// Fuerza la descarga de una previsión nueva.
  Future<void> refrescar() async {
    try {
      final ubicacion = await ref.read(ubicacionProvider.future);
      final estado = await _descargar(ubicacion);
      if (estado.datos != null) {
        state = AsyncData(estado);
      } else {
        // Sin conexión: conservar datos previos y marcarlos como obsoletos.
        final actuales = state.value;
        if (actuales?.datos != null) {
          state = AsyncData(EstadoMeteo(
            datos: actuales!.datos,
            obsoleta: true,
            error: estado.error,
          ));
        } else {
          state = AsyncData(estado);
        }
      }
    } catch (_) {
      state = AsyncData(const EstadoMeteo(
        error: 'No se pudo actualizar la previsión.',
      ));
    }
  }
}
