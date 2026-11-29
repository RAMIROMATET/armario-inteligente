import 'package:material_ui/material_ui.dart';

import '../../core/utils/colores.dart';

/// Círculo redondo de color reutilizable.
class CirculoColor extends StatelessWidget {
  const CirculoColor({
    super.key,
    required this.color,
    this.tamano = 32,
  });

  final Color color;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

/// Diálogo para elegir un color de la paleta base.
class DialogoPaleta extends StatelessWidget {
  const DialogoPaleta({super.key, required this.colorInicial});

  final Color colorInicial;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Elige un color'),
      content: SizedBox(
        width: 320,
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (_, valor) in paletaBase)
              InkWell(
                onTap: () => Navigator.of(context).pop(colorDePaleta(valor)),
                customBorder: const CircleBorder(),
                child: CirculoColor(color: colorDePaleta(valor), tamano: 38),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
