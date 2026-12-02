import 'package:flutter/material.dart';

import 'estado.dart';
import 'ui/componentes.dart';
import 'ui/pagina_dobra_nicho.dart';
import 'ui/pagina_inicial.dart';
import 'ui/pagina_niche_finder.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await carregarChaves();
  runApp(const NicheFinderApp());
}

class NicheFinderApp extends StatelessWidget {
  const NicheFinderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Assistente de Canal Dark',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Cores.fundo,
        colorScheme: const ColorScheme.dark(primary: Cores.azul, surface: Cores.painel),
      ),
      // As 3 telas do app:
      routes: {
        '/': (_) => const PaginaInicial(),
        '/niche-finder': (_) => const PaginaNicheFinder(),
        '/dobra-de-nicho': (_) => const PaginaDobraNicho(),
      },
    );
  }
}
