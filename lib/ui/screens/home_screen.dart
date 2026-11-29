import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database/app_database.dart';
import '../../domain/models/enums.dart';
import '../../providers/app_providers.dart';
import '../../providers/meteo_providers.dart';
import '../../providers/outfit_diario_providers.dart';
import '../widgets/tarjeta_meteo.dart';
import '../widgets/tarjeta_outfit.dart';
import 'historial_screen.dart';
import 'importar_screen.dart';

/// Pantalla principal: meteorología del día y outfit recomendado.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.alCambiarPestana});

  /// Permite a los accesos rápidos cambiar la pestaña activa del shell.
  final void Function(int indice)? alCambiarPestana;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prevision = ref.watch(previsionProvider);
    final outfit = ref.watch(outfitDiarioProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        prevision.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (_, _) => _tarjetaErrorMeteo(ref),
          data: (estado) {
            if (estado.datos == null) {
              return _tarjetaErrorMeteo(ref, mensaje: estado.error);
            }
            return TarjetaMeteo(
              resultado: estado.datos!,
              obsoleta: estado.obsoleta,
              onActualizar: () =>
                  ref.read(previsionProvider.notifier).refrescar(),
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Text(
              'Outfit de hoy',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _hojaMarcarPrenda(context, ref),
              icon: const Icon(Icons.block_outlined, size: 18),
              label: const Text('Prenda no disponible',
                  style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        outfit.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (e, _) => Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('No se pudo generar el outfit: $e'),
            ),
          ),
          data: (estado) => _seccionOutfit(context, ref, estado),
        ),
        const SizedBox(height: 16),
        Text(
          'Accesos rápidos',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _acceso(context, Icons.checkroom, 'Armario',
                () => alCambiarPestana?.call(1)),
            const SizedBox(width: 8),
            _acceso(context, Icons.history, 'Historial',
                () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const HistorialScreen()),
                    )),
            const SizedBox(width: 8),
            _acceso(context, Icons.calendar_month_outlined, 'Calendario',
                () => alCambiarPestana?.call(3)),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // ------------------------------- OUTFIT ---------------------------------

  Widget _seccionOutfit(
    BuildContext context,
    WidgetRef ref,
    EstadoOutfitDiario estado,
  ) {
    final notificador = ref.read(outfitDiarioProvider.notifier);

    // Ya hay outfit registrado hoy.
    if (estado.aceptadoHoy != null) {
      final aceptado = estado.aceptadoHoy!;
      final formato = DateFormat('EEEE d MMMM', 'es');
      return Column(
        children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.check_circle,
                      color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Outfit de hoy registrado · ${formato.format(aceptado.conjunto.fecha)}'
                      '${aceptado.conjunto.tempReal != null ? ' · ${aceptado.conjunto.tempReal!.toStringAsFixed(0)}°C' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          TarjetaOutfit(
            porRol: aceptado.porRol,
            pie: aceptado.conjunto.condicion.isEmpty
                ? null
                : 'Tiempo: ${aceptado.conjunto.condicion}',
          ),
        ],
      );
    }

    // No hay prendas suficientes.
    if (estado.sugerido == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Icon(Icons.checkroom, size: 44),
              const SizedBox(height: 12),
              const Text(
                'Necesitas al menos una prenda de la parte superior, una '
                'inferior y calzado disponibles para crear outfits.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const ImportarScreen()),
                ),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Importar fotografías'),
              ),
            ],
          ),
        ),
      );
    }

    // Outfit sugerido del día.
    final sugerido = estado.sugerido!;
    return Column(
      children: [
        SelectorOcasion(
          actual: notificador.ocasion,
          alElegir: (o) => notificador.cambiarOcasion(o),
        ),
        const SizedBox(height: 8),
        TarjetaOutfit(
          porRol: sugerido.porRol,
          explicaciones: sugerido.explicaciones,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () async {
                  await notificador.aceptar();
                },
                icon: const Icon(Icons.check),
                label: const Text('Me pongo esto'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => notificador.otraCombinacion(),
                icon: const Icon(Icons.shuffle),
                label: const Text('Otra combinación'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ----------------------------- METEOROLOGÍA ------------------------------

  Widget _tarjetaErrorMeteo(WidgetRef ref, {String? mensaje}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.cloud_off_outlined),
                SizedBox(width: 8),
                Text('Meteorología no disponible'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              mensaje ??
                  'No se pudo obtener la previsión. Comprueba tu conexión.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => ref.read(previsionProvider.notifier).refrescar(),
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------- MARCAR PRENDA -------------------------------

  /// Hoja para marcar una prenda como en uso, lavándose o no disponible.
  Future<void> _hojaMarcarPrenda(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(itemRepoProvider);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          builder: (context, controlador) {
            return StreamBuilder<List<Prenda>>(
              stream: repo.verPrendas(),
              builder: (context, snapshot) {
                final prendas = snapshot.data ?? const <Prenda>[];
                if (prendas.isEmpty) {
                  return const Center(child: Text('No hay prendas todavía.'));
                }
                return ListView(
                  controller: controlador,
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Toca una prenda para cambiar su disponibilidad',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    for (final p in prendas)
                      ListTile(
                        leading: const Icon(Icons.checkroom_outlined),
                        title: Text(p.nombre),
                        subtitle: Text(p.disponibilidad.etiqueta),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          final nueva = await _elegirDisponibilidad(context, p);
                          if (nueva != null) {
                            await repo.cambiarDisponibilidad(p.id, nueva);
                            // Regenerar el outfit sin esa prenda si procede.
                            ref.invalidate(outfitDiarioProvider);
                          }
                        },
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Future<Disponibilidad?> _elegirDisponibilidad(
      BuildContext context, Prenda p) async {
    return showDialog<Disponibilidad>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(p.nombre),
        children: [
          for (final d in Disponibilidad.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(d),
              child: Row(
                children: [
                  if (p.disponibilidad == d) const Icon(Icons.check, size: 18),
                  const SizedBox(width: 8),
                  Text(d.etiqueta),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ----------------------------- ACCESOS -----------------------------------

  Widget _acceso(
      BuildContext context, IconData icono, String texto, VoidCallback onTap) {
    final esquema = Theme.of(context).colorScheme;
    return Expanded(
      child: Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Icon(icono, size: 28, color: esquema.primary),
                const SizedBox(height: 6),
                Text(texto, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Selector de la ocasión del día (normal, formal, paseo, deporte).
class SelectorOcasion extends StatelessWidget {
  const SelectorOcasion({super.key, required this.actual, this.alElegir});

  final Ocasion actual;
  final ValueChanged<Ocasion>? alElegir;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final o in Ocasion.values)
          ChoiceChip(
            label: Text(o.etiqueta, style: const TextStyle(fontSize: 12)),
            selected: actual == o,
            onSelected: (_) => alElegir?.call(o),
          ),
      ],
    );
  }
}
