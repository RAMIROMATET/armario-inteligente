import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';

/// Punto de entrada de la aplicación Armario Inteligente (TEVISTO).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Formatos de fecha en español para toda la aplicación.
  await initializeDateFormatting('es_ES', null);

  runApp(const ProviderScope(child: TevistoApp()));
}
