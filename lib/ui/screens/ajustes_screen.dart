import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/meteo_service.dart';
import '../../data/services/reconocimiento_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/meteo_providers.dart';
import '../../providers/outfit_diario_providers.dart';

/// Ajustes: ubicación meteorológica, IA, preferencias y privacidad.
class AjustesScreen extends ConsumerStatefulWidget {
  const AjustesScreen({super.key});

  @override
  ConsumerState<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends ConsumerState<AjustesScreen> {
  final _busqueda = TextEditingController();
  final _endpoint = TextEditingController();
  final _modelo = TextEditingController();
  final _clave = TextEditingController();

  bool _iaActivada = false;
  bool _iaVisible = false;
  bool _exportando = false;
  int _diasSinRepetir = 60;
  bool _cargandoAjustes = true;

  List<Ubicacion> _resultadosBusqueda = [];

  @override
  void initState() {
    super.initState();
    _cargarAjustes();
  }

  @override
  void dispose() {
    _busqueda.dispose();
    _endpoint.dispose();
    _modelo.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _cargarAjustes() async {
    final ajustes = ref.read(ajustesRepoProvider);
    try {
      final config = await ref.read(configIAProvider.future);
      final dias = await ajustes.diasSinRepetir();
      if (!mounted) return;
      setState(() {
        _endpoint.text = config.endpoint;
        _modelo.text = config.modelo;
        _clave.text = config.clave;
        _iaActivada = config.activado;
        _diasSinRepetir = dias;
        _cargandoAjustes = false;
      });
    } catch (_) {
      if (mounted) setState(() => _cargandoAjustes = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ubicacion = ref.watch(ubicacionProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _seccionUbicacion(ubicacion),
        const SizedBox(height: 16),
        _seccionPreferencias(),
        const SizedBox(height: 16),
        _seccionIA(),
        const SizedBox(height: 16),
        _seccionCopiaSeguridad(),
        const SizedBox(height: 16),
        _seccionPrivacidad(),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _tituloSeccion(String texto, IconData icono) {
    return Row(
      children: [
        Icon(icono, size: 20),
        const SizedBox(width: 8),
        Text(texto,
            style:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _seccionUbicacion(AsyncValue<Ubicacion> ubicacion) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloSeccion('Ubicación meteorológica', Icons.place_outlined),
            const SizedBox(height: 8),
            Text(
              ubicacion.value?.etiqueta ?? 'Cargando…',
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 4),
            const Text(
              'Se usa para obtener la previsión de Open-Meteo (servicio '
              'gratuito, sin clave API).',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _busqueda,
                    decoration: const InputDecoration(
                      labelText: 'Buscar localidad',
                      hintText: 'Ej.: Sevilla',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _buscar(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Buscar',
                  onPressed: _buscar,
                  icon: const Icon(Icons.search),
                ),
              ],
            ),
            for (final r in _resultadosBusqueda)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_city_outlined),
                title: Text(r.nombre),
                subtitle: r.pais.isEmpty ? null : Text(r.pais),
                onTap: () => _elegirUbicacion(r),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _buscar() async {
    final texto = _busqueda.text.trim();
    if (texto.length < 2) return;
    final resultados =
        await ref.read(ubicacionProvider.notifier).buscar(texto);
    if (mounted) setState(() => _resultadosBusqueda = resultados);
  }

  Future<void> _elegirUbicacion(Ubicacion u) async {
    await ref.read(ubicacionProvider.notifier).guardar(u);
    // Recargar la previsión para la nueva ubicación.
    ref.invalidate(previsionProvider);
    if (mounted) {
      setState(() => _resultadosBusqueda = []);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ubicación guardada: ${u.etiqueta}')),
      );
    }
  }

  Widget _seccionPreferencias() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloSeccion('Preferencias de outfits', Icons.tune),
            const SizedBox(height: 4),
            Text(
              'No repetir un mismo outfit completo durante: '
              '$_diasSinRepetir días',
              style: const TextStyle(fontSize: 15),
            ),
            Slider(
              value: _diasSinRepetir.toDouble(),
              min: 7,
              max: 180,
              divisions: 173,
              label: '$_diasSinRepetir días',
              onChanged: _cargandoAjustes
                  ? null
                  : (v) => setState(() => _diasSinRepetir = v.round()),
              onChangeEnd: (v) async {
                await ref
                    .read(ajustesRepoProvider)
                    .setDiasSinRepetir(v.round());
              },
            ),
            const Text(
              'Cuando el armario no dé para más, se permitirá repetir '
              'explicándotelo.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _seccionIA() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloSeccion('Identificación con IA', Icons.auto_awesome),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Activar identificación de prendas'),
              subtitle: const Text(
                  'Requiere conexión a Internet y tu propia clave de API.'),
              value: _iaActivada,
              onChanged: _cargandoAjustes
                  ? null
                  : (v) => setState(() => _iaActivada = v),
            ),
            if (_iaActivada) ...[
              const Text(
                'La clave se guarda solo en este dispositivo. Compatible con '
                'cualquier servicio de chat con visión (OpenAI, Azure, '
                'Ollama local…).',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _endpoint,
                decoration: const InputDecoration(
                  labelText: 'Punto de acceso (endpoint)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _modelo,
                decoration: const InputDecoration(
                  labelText: 'Modelo',
                  hintText: 'Ej.: gpt-4o-mini',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _clave,
                obscureText: !_iaVisible,
                decoration: InputDecoration(
                  labelText: 'Clave API',
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: Icon(_iaVisible
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () => setState(() => _iaVisible = !_iaVisible),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _guardarIA,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Guardar configuración de IA'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _guardarIA() async {
    final config = ConfigIA(
      activado: _iaActivada,
      endpoint: _endpoint.text.trim(),
      modelo: _modelo.text.trim(),
      clave: _clave.text.trim(),
    );
    await ref.read(configIAProvider.notifier).guardar(config);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Configuración de IA guardada.')),
      );
    }
  }

  Widget _seccionPrivacidad() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloSeccion('Privacidad', Icons.shield_outlined),
            const SizedBox(height: 8),
            const Text(
              'Todo tu inventario, fotografías e historial se guardan '
              'únicamente en este dispositivo. Solo se envía a Internet lo '
              'estrictamente necesario: la previsión del tiempo y, si la '
              'activas tú, las fotografías que decidas identificar con IA.',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _seccionCopiaSeguridad() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloSeccion('Copia de seguridad', Icons.backup_outlined),
            const SizedBox(height: 8),
            const Text(
              'Exporta todo el armario (fichas, outfits, ajustes y '
              'fotografías) en un archivo ZIP. El mismo archivo sirve para '
              'restaurar aquí o importar en otro dispositivo (Windows o '
              'Android).',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _exportando ? null : _exportarCopia,
                  icon: _exportando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_alt),
                  label: const Text('Exportar copia'),
                ),
                OutlinedButton.icon(
                  onPressed: _exportando ? null : _restaurarCopia,
                  icon: const Icon(Icons.restore),
                  label: const Text('Restaurar copia'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportarCopia() async {
    setState(() => _exportando = true);
    try {
      final ruta = await ref.read(copiaSeguridadProvider).exportar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Copia creada:\n$ruta')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  Future<void> _restaurarCopia() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Restaurar copia de seguridad?'),
        content: const Text(
            'Se sustituirán TODOS los datos actuales (prendas, outfits y '
            'ajustes) por los de la copia. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    try {
      final archivos = await FilePicker.pickFiles(type: FileType.any);
      if (archivos.isEmpty) return;
      final ruta = archivos.first.path;
      if (ruta == null) return;

      setState(() => _exportando = true);
      final resultado =
          await ref.read(copiaSeguridadProvider).restaurar(ruta);

      // Refrescar todo lo que depende de la base de datos.
      ref.invalidate(totalPrendasProvider);
      ref.invalidate(historialProvider);
      ref.invalidate(planificadosProvider);
      ref.invalidate(outfitDiarioProvider);
      ref.invalidate(configIAProvider);
      ref.invalidate(ubicacionProvider);
      ref.invalidate(previsionProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Restaurado: ${resultado.prendas} prendas y '
                '${resultado.conjuntos} outfits.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo restaurar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }
}
