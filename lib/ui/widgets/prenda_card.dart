import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/utils/colores.dart';
import '../../data/database/app_database.dart';
import '../../domain/models/enums.dart';

/// Tarjeta visual de una prenda para la cuadrícula del armario y las listas.
class PrendaCard extends StatelessWidget {
  const PrendaCard({
    super.key,
    required this.prenda,
    this.onTap,
    this.onLongPress,
  });

  final Prenda prenda;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _imagen(context)),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prenda.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    prenda.subcategoria.isEmpty
                        ? prenda.categoria.etiqueta
                        : '${prenda.categoria.etiqueta} · ${prenda.subcategoria}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: esquema.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (prenda.disponibilidad != Disponibilidad.disponible)
              Container(
                color: _colorDisponibilidad(prenda.disponibilidad, esquema),
                padding: const EdgeInsets.symmetric(vertical: 3),
                alignment: Alignment.center,
                child: Text(
                  prenda.disponibilidad.etiqueta,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _imagen(BuildContext context) {
    final ruta = prenda.thumbPath ?? prenda.fotoPath;
    final colorFondo =
        colorDeHex(prenda.colorPrincipal).withValues(alpha: 0.18);

    if (ruta != null) {
      return Image.file(
        File(ruta),
        fit: BoxFit.cover,
        cacheWidth: 400,
        errorBuilder: (_, _, _) => _marcador(colorFondo),
      );
    }
    return _marcador(colorFondo);
  }

  Widget _marcador(Color fondo) {
    final color = colorDeHex(prenda.colorPrincipal);
    return Container(
      color: fondo,
      alignment: Alignment.center,
      child: Icon(
        _iconoCategoria(prenda.categoria),
        size: 42,
        color: color,
      ),
    );
  }

  Color _colorDisponibilidad(Disponibilidad d, ColorScheme esquema) {
    return switch (d) {
      Disponibilidad.enUso => esquema.tertiaryContainer,
      Disponibilidad.lavandose => esquema.secondaryContainer,
      Disponibilidad.noDisponible => esquema.errorContainer,
      Disponibilidad.disponible => Colors.transparent,
    };
  }

  IconData _iconoCategoria(Categoria c) => switch (c) {
        Categoria.camisetas => Icons.checkroom,
        Categoria.camisas => Icons.checkroom,
        Categoria.polos => Icons.checkroom,
        Categoria.jerseys => Icons.dry_cleaning,
        Categoria.sudaderas => Icons.dry_cleaning,
        Categoria.chaquetas => Icons.dry_cleaning,
        Categoria.abrigos => Icons.dry_cleaning,
        Categoria.pantalones => Icons.checkroom,
        Categoria.bermudas => Icons.checkroom,
        Categoria.ropaDeportiva => Icons.sports_handball,
        Categoria.calzado => Icons.hiking,
        Categoria.relojes => Icons.watch,
        Categoria.cinturones => Icons.workspaces,
        Categoria.gorras => Icons.sports_baseball,
        Categoria.bufandas => Icons.sailing,
        Categoria.guantes => Icons.back_hand,
        Categoria.gafas => Icons.visibility,
        Categoria.otrosComplementos => Icons.auto_awesome,
      };
}
