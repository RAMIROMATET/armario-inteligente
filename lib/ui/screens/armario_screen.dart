import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database/app_database.dart';
import '../../domain/models/enums.dart';
import '../../providers/app_providers.dart';
import '../widgets/prenda_card.dart';
import 'importar_screen.dart';
import 'item_form_screen.dart';

/// Armario: cuadrícula con todas las prendas, búsqueda y filtros.
class ArmarioScreen extends ConsumerStatefulWidget {
  const ArmarioScreen({super.key});

  @override
  ConsumerState<ArmarioScreen> createState() => _ArmarioScreenState();
}

class _ArmarioScreenState extends ConsumerState<ArmarioScreen> {
  String _texto = '';
  Categoria? _categoria;
  Estacion? _estacion;
  Disponibilidad? _disponibilidad;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(itemRepoProvider);
    final esquema = Theme.of(context).colorScheme;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => const ItemFormScreen(),
        )),
        icon: const Icon(Icons.add),
        label: const Text('Añadir prenda'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Buscar prenda por nombre…',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _texto = v),
                  ),
                ),
                IconButton(
                  tooltip: 'Importar fotografías',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const ImportarScreen()),
                  ),
                  icon: const Icon(Icons.photo_library_outlined),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _chipCategoria(null, esquema),
                for (final c in Categoria.values) _chipCategoria(c, esquema),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                for (final e in Estacion.values) _chipEstacion(e, esquema),
                const SizedBox(width: 8),
                for (final d in Disponibilidad.values.skip(1))
                  _chipDisponibilidad(d, esquema),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Prenda>>(
              stream: repo.verPrendas(
                categoria: _categoria,
                estacion: _estacion,
                disponibilidad: _disponibilidad,
                texto: _texto,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final prendas = snapshot.data ?? const <Prenda>[];
                if (prendas.isEmpty) {
                  return _estadoVacio(esquema);
                }
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 180,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.74,
                  ),
                  itemCount: prendas.length,
                  itemBuilder: (context, i) {
                    final prenda = prendas[i];
                    return PrendaCard(
                      prenda: prenda,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ItemFormScreen(prendaId: prenda.id),
                        ),
                      ),
                      onLongPress: () =>
                          _hojaDisponibilidad(context, ref, prenda),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipCategoria(Categoria? c, ColorScheme esquema) {
    final seleccionada = _categoria == c;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(c?.etiqueta ?? 'Todas'),
        selected: seleccionada,
        onSelected: (_) => setState(() => _categoria = seleccionada ? null : c),
      ),
    );
  }

  Widget _chipEstacion(Estacion e, ColorScheme esquema) {
    final seleccionada = _estacion == e;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(e.etiqueta),
        selected: seleccionada,
        onSelected: (_) => setState(() => _estacion = seleccionada ? null : e),
      ),
    );
  }

  Widget _chipDisponibilidad(Disponibilidad d, ColorScheme esquema) {
    final seleccionada = _disponibilidad == d;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(d.etiqueta),
        selected: seleccionada,
        onSelected: (_) =>
            setState(() => _disponibilidad = seleccionada ? null : d),
      ),
    );
  }

  Widget _estadoVacio(ColorScheme esquema) {
    final conFiltros =
        _texto.isNotEmpty || _categoria != null || _estacion != null ||
            _disponibilidad != null;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              conFiltros ? Icons.search_off : Icons.checkroom,
              size: 56,
              color: esquema.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              conFiltros ? 'Sin resultados' : 'Tu armario está vacío',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              conFiltros
                  ? 'Prueba a quitar algún filtro.'
                  : 'Pulsa «Añadir prenda» o importa fotografías para empezar.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Hoja inferior para cambiar rápidamente la disponibilidad de una prenda.
Future<void> _hojaDisponibilidad(
  BuildContext context,
  WidgetRef ref,
  Prenda prenda,
) async {
  final repo = ref.read(itemRepoProvider);
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              prenda.nombre,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 4),
          for (final d in Disponibilidad.values)
            ListTile(
              leading: Icon(
                switch (d) {
                  Disponibilidad.disponible => Icons.check_circle_outline,
                  Disponibilidad.enUso => Icons.accessibility_new,
                  Disponibilidad.lavandose => Icons.local_laundry_service,
                  Disponibilidad.noDisponible => Icons.block,
                },
              ),
              title: Text(d.etiqueta),
              trailing: prenda.disponibilidad == d ? const Icon(Icons.check) : null,
              onTap: () {
                repo.cambiarDisponibilidad(prenda.id, d);
                Navigator.of(context).pop();
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
