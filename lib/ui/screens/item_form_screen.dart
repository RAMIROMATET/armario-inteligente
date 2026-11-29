import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/colores.dart';
import '../../data/database/app_database.dart';
import '../../domain/models/enums.dart';
import '../../providers/app_providers.dart';
import '../widgets/dialogo_paleta.dart';

/// Ficha de una prenda: alta, edición, fotografía y clasificación manual.
class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({super.key, this.prendaId});

  final int? prendaId;

  @override
  ConsumerState<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends ConsumerState<ItemFormScreen> {
  final _claveForm = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _subcategoria = TextEditingController();
  final _material = TextEditingController();
  final _tempMin = TextEditingController();
  final _tempMax = TextEditingController();

  Categoria _categoria = Categoria.camisetas;
  Set<Estacion> _estaciones = Estacion.values.toSet();
  Estilo _estilo = Estilo.casual;
  double _formalidad = 2;
  Disponibilidad _disponibilidad = Disponibilidad.disponible;
  Color _colorPrincipal = colorDePaleta(paletaBase[7].$2);
  final List<Color> _secundarios = [];

  String? _fotoPath;
  String? _thumbPath;
  bool _tempsEditadas = false;
  bool _cargando = true;
  bool _guardando = false;
  bool _analizando = false;
  bool _iaCargando = false;

  Prenda? _existente;

  @override
  void initState() {
    super.initState();
    _tempMin.text = _categoria.tempMinDefecto.toStringAsFixed(0);
    _tempMax.text = _categoria.tempMaxDefecto.toStringAsFixed(0);
    _cargar();
  }

  @override
  void dispose() {
    _nombre.dispose();
    _subcategoria.dispose();
    _material.dispose();
    _tempMin.dispose();
    _tempMax.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    if (widget.prendaId == null) {
      setState(() => _cargando = false);
      return;
    }
    final prenda = await ref.read(itemRepoProvider).prendaPorId(widget.prendaId!);
    if (prenda == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    setState(() {
      _existente = prenda;
      _nombre.text = prenda.nombre;
      _subcategoria.text = prenda.subcategoria;
      _material.text = prenda.material ?? '';
      _categoria = prenda.categoria;
      _estaciones = prenda.estaciones;
      _estilo = prenda.estilo;
      _formalidad = prenda.formalidad.toDouble();
      _disponibilidad = prenda.disponibilidad;
      _colorPrincipal = colorDeHex(prenda.colorPrincipal);
      _secundarios
        ..clear()
        ..addAll(coloresSecundariosDe(prenda.coloresSecundarios));
      _tempMin.text = prenda.tempMin?.toStringAsFixed(0) ?? '';
      _tempMax.text = prenda.tempMax?.toStringAsFixed(0) ?? '';
      _fotoPath = prenda.fotoPath;
      _thumbPath = prenda.thumbPath;
      _cargando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final enEdicion = _existente != null;
    final iaDisponible = ref.watch(configIAProvider).value?.valida ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(enEdicion ? 'Editar prenda' : 'Nueva prenda'),
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _claveForm,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _seccionFoto(iaDisponible),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nombre,
                    decoration: const InputDecoration(
                      labelText: 'Nombre o descripción',
                      hintText: 'Ej.: Camisa azul de cuadros',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Escribe un nombre' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Categoria>(
                    initialValue: _categoria,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: [
                      for (final c in Categoria.values)
                        DropdownMenuItem(value: c, child: Text(c.etiqueta)),
                    ],
                    onChanged: (c) => _cambiarCategoria(c),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _subcategoria,
                    decoration: const InputDecoration(
                      labelText: 'Subcategoría (opcional)',
                      hintText: 'Ej.: manga larga, vaquero, zapatilla…',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 16),
                  _tituloSeccion('Color principal'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      CirculoColor(color: _colorPrincipal, tamano: 40),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: _elegirColorPrincipal,
                        child: const Text('Elegir color'),
                      ),
                      const SizedBox(width: 8),
                      if (_fotoPath != null)
                        TextButton(
                          onPressed: _analizando ? null : _analizarColoresFoto,
                          child: _analizando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : const Text('Detectar de la foto'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _tituloSeccion('Colores secundarios'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final c in _secundarios)
                        InputChip(
                          avatar: CirculoColor(color: c, tamano: 22),
                          label: const Text('Quitar'),
                          onDeleted: () => setState(() => _secundarios.remove(c)),
                          onPressed: () =>
                              setState(() => _secundarios.remove(c)),
                        ),
                      OutlinedButton.icon(
                        onPressed: _anadirColorSecundario,
                        icon: const Icon(Icons.add),
                        label: const Text('Añadir'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _tituloSeccion('Estaciones recomendadas'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final e in Estacion.values)
                        FilterChip(
                          label: Text(e.etiqueta),
                          selected: _estaciones.contains(e),
                          onSelected: (sel) => setState(() {
                            sel
                                ? _estaciones.add(e)
                                : _estaciones.remove(e);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _tituloSeccion('Temperatura de uso (°C)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _tempMin,
                          decoration: const InputDecoration(
                            labelText: 'Mínima',
                            suffixText: '°C',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _tempsEditadas = true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _tempMax,
                          decoration: const InputDecoration(
                            labelText: 'Máxima',
                            suffixText: '°C',
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _tempsEditadas = true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<Estilo>(
                    initialValue: _estilo,
                    decoration: const InputDecoration(labelText: 'Estilo'),
                    items: [
                      for (final e in Estilo.values)
                        DropdownMenuItem(value: e, child: Text(e.etiqueta)),
                    ],
                    onChanged: (e) => setState(() => _estilo = e!),
                  ),
                  const SizedBox(height: 16),
                  _tituloSeccion('Formalidad: ${_formalidad.round()} de 5'),
                  Slider(
                    value: _formalidad,
                    min: 1,
                    max: 5,
                    divisions: 4,
                    label: switch (_formalidad.round()) {
                      1 => 'Muy informal',
                      2 => 'Informal',
                      3 => 'Versátil',
                      4 => 'Formal',
                      _ => 'Muy formal',
                    },
                    onChanged: (v) => setState(() => _formalidad = v),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _material,
                    decoration: const InputDecoration(
                      labelText: 'Material (si se conoce)',
                      hintText: 'Ej.: algodón, lana, ante…',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<Disponibilidad>(
                    initialValue: _disponibilidad,
                    decoration:
                        const InputDecoration(labelText: 'Disponibilidad'),
                    items: [
                      for (final d in Disponibilidad.values)
                        DropdownMenuItem(value: d, child: Text(d.etiqueta)),
                    ],
                    onChanged: (d) => setState(() => _disponibilidad = d!),
                  ),
                  if (enEdicion) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Dada de alta el ${_fechaCorta(_existente!.fechaAlta)} · '
                      'usada ${_existente!.vecesUsado} ${_existente!.vecesUsado == 1 ? 'vez' : 'veces'}'
                      '${_existente!.ultimoUso != null ? ' · último uso: ${_fechaCorta(_existente!.ultimoUso!)}' : ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _guardando ? null : _guardar,
                    icon: _guardando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check),
                    label: const Text('Guardar prenda'),
                  ),
                  if (enEdicion) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _eliminar,
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            Theme.of(context).colorScheme.error,
                      ),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Eliminar prenda'),
                    ),
                  ],
                  const SizedBox(height: 32),
                ],
              ),
            ),
    );
  }

  Widget _tituloSeccion(String texto) => Text(
        texto,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      );

  Widget _seccionFoto(bool iaDisponible) {
    final ruta = _thumbPath ?? _fotoPath;
    return Card(
      child: Column(
        children: [
          GestureDetector(
            onTap: () => _elegirFoto(false),
            child: Container(
              height: 200,
              width: double.infinity,
              color: _colorPrincipal.withValues(alpha: 0.15),
              child: ruta != null
                  ? Image.file(
                      File(ruta),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(Icons.add_a_photo, size: 48),
                      ),
                    )
                  : const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo, size: 44),
                          SizedBox(height: 8),
                          Text('Toca para añadir una fotografía'),
                        ],
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _elegirFoto(false),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Galería o carpeta'),
                ),
                if (Platform.isAndroid)
                  OutlinedButton.icon(
                    onPressed: () => _elegirFoto(true),
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Cámara'),
                  ),
                if (ruta != null && iaDisponible)
                  FilledButton.tonalIcon(
                    onPressed: _iaCargando ? null : _identificarConIA,
                    icon: _iaCargando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome),
                    label: const Text('Identificar con IA'),
                  ),
                if (ruta != null)
                  IconButton(
                    tooltip: 'Quitar foto',
                    onPressed: _quitarFoto,
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _cambiarCategoria(Categoria? c) {
    if (c == null) return;
    setState(() => _categoria = c);
    if (!_tempsEditadas) {
      setState(() {
        _tempMin.text = c.tempMinDefecto.toStringAsFixed(0);
        _tempMax.text = c.tempMaxDefecto.toStringAsFixed(0);
      });
    }
  }

  Future<void> _elegirFoto(bool desdeCamara) async {
    String? origen;
    try {
      if (desdeCamara) {
        final foto = await ImagePicker()
            .pickImage(source: ImageSource.camera, imageQuality: 90);
        origen = foto?.path;
      } else {
        final archivo = await FilePicker.pickFile(type: FileType.image);
        origen = archivo?.path;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo elegir la imagen: $e')),
        );
      }
      return;
    }
    if (origen == null) return;

    setState(() => _guardando = true);
    try {
      final servicio = ref.read(imageServiceProvider);
      final nombreBase =
          _nombre.text.trim().isEmpty ? 'prenda' : _nombre.text.trim();
      final r = await servicio.preparar(origen, nombre: nombreBase);
      // Borra las fotos anteriores de esta prenda (si no es la misma ruta).
      final servicioBorrado = ref.read(imageServiceProvider);
      await servicioBorrado.borrar(
        (_fotoPath != null && _fotoPath != r.foto) ? _fotoPath : null,
        (_thumbPath != null && _thumbPath != r.miniatura) ? _thumbPath : null,
      );
      setState(() {
        _fotoPath = r.foto;
        _thumbPath = r.miniatura;
      });
      await _analizarColoresFoto();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo procesar la imagen: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _analizarColoresFoto() async {
    if (_fotoPath == null) return;
    setState(() => _analizando = true);
    final servicio = ref.read(imageServiceProvider);
    final analisis = await servicio.analizarColoresArchivo(_fotoPath!);
    if (mounted) {
      setState(() {
        _analizando = false;
        if (analisis != null) {
          _colorPrincipal = colorDeHex(analisis.principal);
          _secundarios
            ..clear()
            ..addAll(
              analisis.secundarios.map(colorDeHex).where(
                    (c) => c != _colorPrincipal,
                  ),
            );
        }
      });
    }
  }

  /// Pide a la IA que identifique la prenda y rellena la ficha.
  ///
  /// Los campos que la IA no identificó con confianza no se tocan.
  Future<void> _identificarConIA() async {
    if (_fotoPath == null) return;
    final config = ref.read(configIAProvider).value;
    if (config == null || !config.valida) return;

    setState(() => _iaCargando = true);
    try {
      final sugerencia = await ref.read(reconocimientoProvider).analizar(
            rutaFoto: _fotoPath!,
            config: config,
            nombrePista: _nombre.text,
          );
      if (!mounted) return;
      if (sugerencia == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'La IA no identificó la prenda con suficiente confianza '
                '(o no hay conexión). Revisa los datos manualmente.'),
          ),
        );
        return;
      }
      setState(() {
        if (sugerencia.categoria != null) {
          _categoria = sugerencia.categoria!;
          if (!_tempsEditadas) {
            _tempMin.text =
                sugerencia.tempMin?.toStringAsFixed(0) ??
                    _categoria.tempMinDefecto.toStringAsFixed(0);
            _tempMax.text =
                sugerencia.tempMax?.toStringAsFixed(0) ??
                    _categoria.tempMaxDefecto.toStringAsFixed(0);
          }
        }
        if (sugerencia.subcategoria != null && _subcategoria.text.isEmpty) {
          _subcategoria.text = sugerencia.subcategoria!;
        }
        if (sugerencia.estilo != null) _estilo = sugerencia.estilo!;
        if (sugerencia.formalidad != null) {
          _formalidad = sugerencia.formalidad!.toDouble();
        }
        if (sugerencia.estaciones.isNotEmpty) {
          _estaciones = sugerencia.estaciones;
        }
        if (sugerencia.tempMin != null) {
          _tempMin.text = sugerencia.tempMin!.toStringAsFixed(0);
          _tempsEditadas = true;
        }
        if (sugerencia.tempMax != null) {
          _tempMax.text = sugerencia.tempMax!.toStringAsFixed(0);
          _tempsEditadas = true;
        }
        if (sugerencia.material != null && _material.text.isEmpty) {
          _material.text = sugerencia.material!;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Identificada con IA (confianza ${(sugerencia.confianza * 100).round()}%). '
              'Revisa los datos antes de guardar.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _iaCargando = false);
    }
  }

  Future<void> _quitarFoto() async {
    final servicio = ref.read(imageServiceProvider);
    await servicio.borrar(_fotoPath, _thumbPath);
    setState(() {
      _fotoPath = null;
      _thumbPath = null;
    });
  }

  Future<void> _elegirColorPrincipal() async {
    final elegido = await showDialog<Color>(
      context: context,
      builder: (_) => DialogoPaleta(colorInicial: _colorPrincipal),
    );
    if (elegido != null) setState(() => _colorPrincipal = elegido);
  }

  Future<void> _anadirColorSecundario() async {
    final elegido = await showDialog<Color>(
      context: context,
      builder: (_) => DialogoPaleta(colorInicial: _colorPrincipal),
    );
    if (elegido != null && !_secundarios.contains(elegido)) {
      setState(() => _secundarios.add(elegido));
    }
  }

  Future<void> _guardar() async {
    if (!_claveForm.currentState!.validate()) return;
    setState(() => _guardando = true);

    final repo = ref.read(itemRepoProvider);
    final tempMin = double.tryParse(_tempMin.text.trim().replaceAll(',', '.'));
    final tempMax = double.tryParse(_tempMax.text.trim().replaceAll(',', '.'));

    try {
      if (_existente != null) {
        final p = _existente!;
        await repo.actualizar(p.copyWith(
          nombre: _nombre.text.trim(),
          categoria: _categoria,
          subcategoria: _subcategoria.text.trim(),
          colorPrincipal: hexDeColor(_colorPrincipal),
          coloresSecundarios:
              _secundarios.map(hexDeColor).join(','),
          estaciones: _estaciones.isEmpty
              ? Estacion.values.toSet()
              : _estaciones,
          tempMin: Value(tempMin),
          tempMax: Value(tempMax),
          estilo: _estilo,
          formalidad: _formalidad.round(),
          material: Value(
              _material.text.trim().isEmpty ? null : _material.text.trim()),
          disponibilidad: _disponibilidad,
          fotoPath: Value(_fotoPath),
          thumbPath: Value(_thumbPath),
        ));
      } else {
        await repo.insertar(ItemsCompanion.insert(
          nombre: _nombre.text.trim(),
          categoria: _categoria,
          colorPrincipal: hexDeColor(_colorPrincipal),
          subcategoria: Value(_subcategoria.text.trim()),
          coloresSecundarios:
              Value(_secundarios.map(hexDeColor).join(',')),
          estaciones: Value(_estaciones.isEmpty
              ? Estacion.values.toSet()
              : _estaciones),
          tempMin: Value(tempMin),
          tempMax: Value(tempMax),
          estilo: Value(_estilo),
          formalidad: Value(_formalidad.round()),
          material: Value(
              _material.text.trim().isEmpty ? null : _material.text.trim()),
          disponibilidad: Value(_disponibilidad),
          fotoPath: Value(_fotoPath),
          thumbPath: Value(_thumbPath),
        ));
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _eliminar() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar prenda?'),
        content: Text(
            'Se eliminará «${_existente?.nombre}» y su fotografía. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    final servicio = ref.read(imageServiceProvider);
    await servicio.borrar(_fotoPath, _thumbPath);
    await ref.read(itemRepoProvider).eliminar(_existente!.id);
    if (mounted) Navigator.of(context).pop();
  }

  String _fechaCorta(DateTime f) =>
      '${f.day}/${f.month}/${f.year}';
}
