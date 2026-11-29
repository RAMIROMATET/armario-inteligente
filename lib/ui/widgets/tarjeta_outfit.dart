import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/utils/colores.dart';
import '../../data/database/app_database.dart';
import '../../domain/models/enums.dart';
import 'dialogo_paleta.dart';

/// Tarjeta que muestra un outfit (sugerido o ya registrado) con las
/// fotografías grandes de cada prenda.
class TarjetaOutfit extends StatelessWidget {
  const TarjetaOutfit({
    super.key,
    required this.porRol,
    this.explicaciones = const [],
    this.pie,
  });

  final Map<Rol, List<Prenda>> porRol;
  final List<String> explicaciones;
  final String? pie;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final principales = [
      ...?porRol[Rol.parteSuperior],
      ...?porRol[Rol.parteInferior],
      ...?porRol[Rol.calzado],
      ...?porRol[Rol.abrigo],
    ];
    final accesorios = [
      ...?porRol[Rol.reloj],
      ...?porRol[Rol.cinturon],
      ...?porRol[Rol.complemento],
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (final prenda in principales.take(4))
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: AspectRatio(
                        aspectRatio: 0.8,
                        child: _imagenPrenda(prenda),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final prenda in principales)
                  Chip(
                    avatar: CirculoColor(
                        color: colorDeHex(prenda.colorPrincipal), tamano: 18),
                    label: Text(
                      prenda.nombre,
                      style: const TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                for (final prenda in accesorios)
                  Chip(
                    avatar: Icon(Icons.star_border, size: 16),
                    label: Text(
                      '${prenda.categoria.etiqueta}: ${prenda.nombre}',
                      style: const TextStyle(fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (explicaciones.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final e in explicaciones)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline,
                          size: 15, color: esquema.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          e,
                          style: TextStyle(
                            fontSize: 12,
                            color: esquema.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (pie != null) ...[
              const SizedBox(height: 8),
              Text(pie!,
                  style:
                      TextStyle(fontSize: 11, color: esquema.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _imagenPrenda(Prenda prenda) {
    final ruta = prenda.thumbPath ?? prenda.fotoPath;
    if (ruta != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          File(ruta),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _marcador(prenda),
        ),
      );
    }
    return _marcador(prenda);
  }

  Widget _marcador(Prenda prenda) {
    final color = colorDeHex(prenda.colorPrincipal);
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(6),
      child: Text(
        prenda.nombre,
        textAlign: TextAlign.center,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
