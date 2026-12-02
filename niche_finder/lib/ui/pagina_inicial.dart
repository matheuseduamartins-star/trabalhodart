import 'package:flutter/material.dart';

import 'barra_topo.dart';
import 'componentes.dart';

/// Tela inicial: escolhe entre as duas ferramentas.
class PaginaInicial extends StatelessWidget {
  const PaginaInicial({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BarraTopo(
                    voltar: false,
                    icone: Icons.dark_mode_outlined,
                    titulo: 'Assistente de Canal Dark',
                    subtitulo: 'Ferramentas para encontrar nichos e escalar canais sem aparecer.',
                  ),
                  const SizedBox(height: 50),
                  const IconeGrande(icone: Icons.insights),
                  const SizedBox(height: 20),
                  const Text(
                    'O que você quer descobrir hoje?',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Cores.texto),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Use dados reais do YouTube para achar nichos com pouca concorrência\n'
                    'e entender o que faz os vídeos de um canal estourarem.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: Cores.fraco, height: 1.5),
                  ),
                  const SizedBox(height: 40),
                  GradeResponsiva(larguraMin: 380, espaco: 20, filhos: [
                    _CartaoFerramenta(
                      icone: Icons.travel_explore,
                      titulo: 'Niche Finder',
                      descricao: 'Encontre canais com potencial e vídeos que estão explodindo agora.',
                      itens: const [
                        'Canais explodindo, subindo rápido e com alta tração',
                        'Vídeos virais com score de 1 a 99',
                        'Competição do nicho pela mediana de inscritos',
                      ],
                      rota: '/niche-finder',
                    ),
                    _CartaoFerramenta(
                      icone: Icons.account_tree_outlined,
                      titulo: 'Dobra de Nicho',
                      descricao: 'Cole um canal de referência e descubra para onde escalar.',
                      itens: const [
                        'DNA do canal: o que fez os outliers vencerem',
                        'Mar de ideias e subnichos para aprofundar',
                        'Dobras para outros nichos e adaptação de mercado',
                      ],
                      rota: '/dobra-de-nicho',
                    ),
                  ]),
                  const SizedBox(height: 40),
                  const Text(
                    'Trabalho escolar · feito em Flutter/Dart · dados da YouTube Data API v3',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Cores.fraco),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CartaoFerramenta extends StatelessWidget {
  const _CartaoFerramenta({
    required this.icone,
    required this.titulo,
    required this.descricao,
    required this.itens,
    required this.rota,
  });

  final IconData icone;
  final String titulo;
  final String descricao;
  final List<String> itens;
  final String rota;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Cores.painel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Cores.borda),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pushNamed(rota),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconeGrande(icone: icone, tamanho: 48, centralizar: false),
            const SizedBox(height: 18),
            Text(titulo, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Cores.texto)),
            const SizedBox(height: 6),
            Text(descricao, style: const TextStyle(fontSize: 14, color: Cores.fraco)),
            const SizedBox(height: 16),
            for (final item in itens)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.check_circle_outline, size: 16, color: Cores.verde),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item, style: const TextStyle(fontSize: 13, color: Cores.texto))),
                ]),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pushNamed(rota),
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: Text('Abrir $titulo'),
            ),
          ]),
        ),
      ),
    );
  }
}
