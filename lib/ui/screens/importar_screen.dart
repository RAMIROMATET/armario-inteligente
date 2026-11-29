import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/utils/colores.dart';
import '../../data/database/app_database.dart';
import '../../data/services/reconocimiento_service.dart';
import '../../domain/models/enums.dart';
import '../../providers/app_providers.dart';
import '../widgets/dialogo_paleta.dart';

/// Una fotografía preparada que espera la clasificación del usuario.
class _Pendiente {
  _Pendiente({
    required this.nombre,
    required this.fotoPath,
    required this.thumbPath,
    required this.principal,
    required this.secundarios,
  });

  final String fotoPath;
  final String thumbPath;
  String nombre;
  Categoria categoria = Categoria.otrosComplementos;
  Color principal;
  final List<Color> secundarios;
}

/// Importación por lotes de fotografías: prepara las imágenes, detecta
/// el color principal localmente y permite clasificar cada prenda
/// antes de guardar.
class ImportarScreen extends ConsumerStatefulWidget {
  const ImportarScreen({super.key});

  @override
  ConsumerState<ImportarScreen> createState() => _ImportarScreenState();
}

class _ImportarScreenState extends ConsumerState<ImportarScreen> {
  final List<_Pendiente> _pendientes = [];
  bool _procesando = false;
  bool _iaActiva = false;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _refrescarConteo();
    _cargarConfigIA();
  }

  Future<void> _cargarConfigIA() async {
    try {
      final config = await ref.read(configIAProvider.future);
      if (mounted) setState(() => _iaActiva = config.valida);
    } catch (_) {
      if (mounted) setState(() => _iaActiva = false);
    }
  }

  Future<void> _refrescarConteo() async {
    final total = await ref.read(itemRepoProvider).contar();
    if (mounted) setState(() => _total = total);
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Importar fotografías')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _procesando ? null : _elegirFotos,
                        icon: const Icon(Icons.photo_library),
                        label: const Text('Elegir fotografías'),
                      ),
                    ),
                    if (Platform.isAndroid) ...[
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: _procesando ? null : _hacerFoto,
                        icon: const Icon(Icons.photo_camera),
                        label: const Text('Cámara'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Prendas en el armario: $_total de 1 000.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_iaActiva)
                  Text(
                    'IA activada: se intentará identificar la categoría de cada prenda. Revisa el resultado antes de guardar.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (_procesando)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Text('Preparando imágenes…'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _pendientes.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.photo_library_outlined,
                              size: 56, color: esquema.onSurfaceVariant),
                          const SizedBox(height: 16),
                          const Text(
                            'Selecciona una o varias fotografías',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Se optimizarán automáticamente y la app intentará '
                            'detectar el color principal. Revisa la categoría '
                            'de cada prenda antes de guardar.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: _pendientes.length,
                    itemBuilder: (context, i) {
                      final item = _pendientes[i];
                      return _fila(item, i);
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _pendientes.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  onPressed: _procesando ? null : _guardarTodo,
                  icon: const Icon(Icons.save),
                  label: Text('Guardar ${_pendientes.length} prendas'),
                ),
              ),
            ),
    );
  }

  Widget _fila(_Pendiente item, int indice) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                File(item.thumbPath),
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: 64,
                  height: 64,
                  color: item.principal.withValues(alpha: 0.2),
                  child: Icon(Icons.checkroom, color: item.principal),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    initialValue: item.nombre,
                    decoration: const InputDecoration(
                      labelText: 'Nombre',
                      isDense: true,
                    ),
                    onChanged: (v) => item.nombre = v,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<Categoria>(
                    initialValue: item.categoria,
                    decoration: const InputDecoration(
                      labelText: 'Categoría',
                      isDense: true,
                    ),
                    isExpanded: true,
                    items: [
                      for (final c in Categoria.values)
                        DropdownMenuItem(value: c, child: Text(c.etiqueta)),
                    ],
                    onChanged: (c) => setState(() {
                      if (c != null) item.categoria = c;
                    }),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        'Temperatura: ${item.categoria.tempMinDefecto.toStringAsFixed(0)}…${item.categoria.tempMaxDefecto.toStringAsFixed(0)} °C',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const Spacer(),
                      CirculoColor(color: item.principal, tamano: 24),
                      for (final c in item.secundarios) ...[
                        const SizedBox(width: 4),
                        CirculoColor(color: c, tamano: 18),
                      ],
                      IconButton(
                        tooltip: 'Cambiar color principal',
                        icon: const Icon(Icons.palette_outlined, size: 20),
                        onPressed: () async {
                          final elegido = await showDialog<Color>(
                            context: context,
                            builder: (_) => DialogoPaleta(
                                colorInicial: item.principal),
                          );
                          if (elegido != null) {
                            setState(() => item.principal = elegido);
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Quitar de la lista',
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () => setState(() {
                          _pendientes.removeAt(indice);
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _elegirFotos() async {
    try {
      final archivos = await FilePicker.pickFiles(type: FileType.image);
      final rutas = archivos
          .map((f) => f.path)
          .whereType<String>()
          .toList();
      await _procesar(rutas);
    } catch (e) {
      _error('No se pudo elegir las imágenes: $e');
    }
  }

  Future<void> _hacerFoto() async {
    try {
      final foto = await ImagePicker()
          .pickImage(source: ImageSource.camera, imageQuality: 90);
      if (foto == null) return;
      await _procesar([foto.path]);
    } catch (e) {
      _error('No se pudo hacer la foto: $e');
    }
  }

  Future<void> _procesar(List<String> rutas) async {
    if (rutas.isEmpty) return;
    setState(() => _procesando = true);

    final servicio = ref.read(imageServiceProvider);

    final yaHay = _total + _pendientes.length;
    final cupo = 1000 - yaHay;
    if (cupo <= 0) {
      _error('El armario está lleno (máximo 1 000 prendas).');
      setState(() => _procesando = false);
      return;
    }
    final aceptadas = rutas.take(cupo).toList();

    // Configuración de IA (una sola vez por lote).
    ConfigIA? configIA;
    if (_iaActiva) {
      try {
        configIA = await ref.read(configIAProvider.future);
        if (configIA != null && !configIA.valida) configIA = null;
      } catch (_) {
        configIA = null;
      }
    }

    for (final ruta in aceptadas) {
      try {
        final nombreBase = p.basenameWithoutExtension(ruta)
            .replaceAll(RegExp(r'[_\-]+'), ' ')
            .trim();
        final r = await servicio.preparar(ruta, nombre: nombreBase);
        final analisis = await servicio.analizarColoresArchivo(r.foto);

        // Clasificación automática con IA si está configurada.
        SugerenciaReconocimiento? sugerencia;
        if (configIA != null) {
          sugerencia = await ref.read(reconocimientoProvider).analizar(
                rutaFoto: r.foto,
                config: configIA,
                nombrePista: nombreBase,
              );
        }

        if (mounted) {
          setState(() {
            final item = _Pendiente(
              nombre: nombreBase.isEmpty
                  ? 'Prenda ${_pendientes.length + 1}'
                  : _mayuscula(nombreBase),
              fotoPath: r.foto,
              thumbPath: r.miniatura,
              principal:
                  analisis != null ? colorDeHex(analisis.principal) : colorDePaleta(paletaBase[1].$2),
              secundarios: analisis != null
                  ? analisis.secundarios.map(colorDeHex).toList()
                  : const <Color>[],
            );
            if (sugerencia?.categoria != null) {
              item.categoria = sugerencia!.categoria!;
            }
            _pendientes.add(item);
          });
        }
      } catch (_) {
        _error('No se pudo procesar: ${p.basename(ruta)}');
      }
    }
    await _refrescarConteo();
    if (mounted) setState(() => _procesando = false);
  }

  Future<void> _guardarTodo() async {
    setState(() => _procesando = true);
    final repo = ref.read(itemRepoProvider);
    try {
      for (final item in _pendientes) {
        await repo.insertar(ItemsCompanion.insert(
          nombre: item.nombre.trim().isEmpty
              ? 'Prenda'
              : item.nombre.trim(),
          categoria: item.categoria,
          colorPrincipal: hexDeColor(item.principal),
          coloresSecundarios:
              Value(item.secundarios.map(hexDeColor).join(',')),
          tempMin: Value(item.categoria.tempMinDefecto),
          tempMax: Value(item.categoria.tempMaxDefecto),
          fotoPath: Value(item.fotoPath),
          thumbPath: Value(item.thumbPath),
        ));
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${_pendientes.length} prendas guardadas en el armario.'),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      _error('No se pudieron guardar las prendas: $e');
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  void _error(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  String _mayuscula(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}
