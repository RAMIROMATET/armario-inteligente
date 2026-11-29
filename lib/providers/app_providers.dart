import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database/app_database.dart';
import '../data/repositories/ajustes_repository.dart';
import '../data/repositories/item_repository.dart';
import '../data/repositories/outfit_repository.dart';
import '../data/services/backup_service.dart';
import '../data/services/image_service.dart';
import '../data/services/reconocimiento_service.dart';

/// Base de datos compartida por toda la aplicación.
final baseDatosProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final itemRepoProvider =
    Provider<ItemRepository>((ref) => ItemRepository(ref.watch(baseDatosProvider)));

final outfitRepoProvider = Provider<OutfitRepository>(
    (ref) => OutfitRepository(ref.watch(baseDatosProvider)));

final ajustesRepoProvider = Provider<AjustesRepository>(
    (ref) => AjustesRepository(ref.watch(baseDatosProvider)));

final imageServiceProvider = Provider<ImageService>((ref) => ImageService());

/// Número total de prendas del armario, en tiempo real.
final totalPrendasProvider = StreamProvider<int>(
    (ref) => ref.watch(itemRepoProvider).verConteo());

final reconocimientoProvider =
    Provider<ReconocimientoIA>((ref) => ReconocimientoIA());

final copiaSeguridadProvider = Provider<CopiaSeguridadService>(
    (ref) => CopiaSeguridadService(ref.watch(baseDatosProvider)));

/// Configuración de la IA, cargada y persistida en la base de datos local.
final configIAProvider =
    AsyncNotifierProvider<ConfigIANotificador, ConfigIA>(
        ConfigIANotificador.new);

class ConfigIANotificador extends AsyncNotifier<ConfigIA> {
  @override
  Future<ConfigIA> build() async {
    final ajustes = ref.watch(ajustesRepoProvider);
    final json = await ajustes.leerJson('config_ia');
    if (json == null) return const ConfigIA();
    return ConfigIA.deJson(json);
  }

  Future<void> guardar(ConfigIA config) async {
    await ref.read(ajustesRepoProvider).guardarJson('config_ia', config.aJson());
    state = AsyncData(config);
  }
}
