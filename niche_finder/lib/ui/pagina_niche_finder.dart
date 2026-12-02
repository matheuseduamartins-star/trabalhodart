import 'package:flutter/material.dart';

import '../estado.dart';
import 'barra_topo.dart';
import 'niche_finder_panel.dart';
import 'viral_panel.dart';

/// Página 1: Niche Finder + Vídeos Virais.
class PaginaNicheFinder extends StatelessWidget {
  const PaginaNicheFinder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BarraTopo(
                icone: Icons.travel_explore,
                titulo: 'Niche Finder',
                subtitulo: 'Canais com potencial e vídeos que estão explodindo agora.',
              ),
              const SizedBox(height: 16),
              ValueListenableBuilder<String>(
                valueListenable: chaveApi,
                builder: (context, chave, _) => LayoutBuilder(builder: (context, c) {
                  // A key faz os painéis recarregarem quando a chave muda.
                  final service = servicoAtual();
                  final niche = NicheFinderPanel(key: ValueKey('n$chave'), service: service);
                  final viral = ViralPanel(key: ValueKey('v$chave'), service: service);
                  if (c.maxWidth >= 1100) {
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 3, child: niche),
                      const SizedBox(width: 20),
                      Expanded(flex: 2, child: viral),
                    ]);
                  }
                  return Column(children: [niche, const SizedBox(height: 20), viral]);
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
