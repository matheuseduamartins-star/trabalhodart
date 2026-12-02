import 'package:flutter/material.dart';

import '../estado.dart';
import '../models.dart';
import '../services/ia_nicho.dart';
import 'barra_topo.dart';
import 'componentes.dart';

/// Caixa do "Estudo sincero da IA" dentro do Niche Finder.
class PainelEstudoNicho extends StatelessWidget {
  const PainelEstudoNicho({
    super.key,
    required this.carregando,
    required this.aviso,
    required this.erro,
    required this.estudo,
    required this.canais,
    required this.onGerar,
  });

  final bool carregando;
  final String aviso;
  final String? erro;
  final EstudoNicho? estudo;
  final List<Canal> canais;
  final VoidCallback onGerar;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: chaveGemini,
      builder: (context, chave, _) {
        final e = estudo;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Cores.roxo.withAlpha(14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Cores.roxo.withAlpha(90)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.auto_awesome, color: Cores.roxo, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Estudo sincero da IA',
                      style: TextStyle(fontWeight: FontWeight.w700, color: Cores.texto)),
                  Text(
                    chave.isEmpty
                        ? 'Ligue a IA (Gemini, grátis) para ela dizer, com os números da busca, se vale a pena '
                            'entrar nesse nicho e quais canais são oportunidade de verdade.'
                        : carregando
                            ? (aviso.isEmpty ? 'A IA está estudando os canais da busca…' : aviso)
                            : erro ??
                                (e == null
                                    ? 'A IA lê os canais desta busca e diz se um canal NOVO tem chance aqui.'
                                    : 'Estudo feito por IA (${e.modelo}) com os números desta busca. '
                                        'Confira antes de decidir.'),
                    style: TextStyle(fontSize: 12, color: erro != null ? Cores.laranja : Cores.fraco, height: 1.4),
                  ),
                ]),
              ),
              const SizedBox(width: 12),
              if (carregando)
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              else
                FilledButton.icon(
                  onPressed: () async {
                    if (chaveGemini.value.isEmpty) await configurarChaveIA(context);
                    if (chaveGemini.value.isNotEmpty) onGerar();
                  },
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: Text(chave.isEmpty
                      ? 'Ligar IA'
                      : e == null
                          ? 'Estudar nicho'
                          : 'Estudar de novo'),
                ),
            ]),
            if (e != null && !carregando) ...[
              const SizedBox(height: 16),
              _Resultado(estudo: e, canais: canais),
            ],
          ]),
        );
      },
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado({required this.estudo, required this.canais});
  final EstudoNicho estudo;
  final List<Canal> canais;

  Color get _cor {
    final v = estudo.veredito.toLowerCase();
    if (v.startsWith('vale')) return Cores.verde;
    if (v.startsWith('talvez')) return Cores.laranja;
    return Cores.vermelho;
  }

  Canal? _canal(String nome) {
    final n = nome.toLowerCase().replaceAll('"', '').trim();
    for (final c in canais) {
      if (c.nome.toLowerCase() == n) return c;
    }
    for (final c in canais) {
      if (n.contains(c.nome.toLowerCase()) || c.nome.toLowerCase().contains(n)) return c;
    }
    return null;
  }

  Widget _rotulo(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 11, letterSpacing: 1.2, color: Cores.fraco)),
      );

  Widget _cartaoCanal(BuildContext context, CanalCitado c, Color cor) {
    final canal = _canal(c.canal);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Cores.card,
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: cor, width: 3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: canal == null ? null : () => abrirNoYouTube(context, demo: canal.ehDemo, url: canal.url),
          child: Row(children: [
            Flexible(
              child: Text(c.canal,
                  style: const TextStyle(fontSize: 13, color: Cores.texto, fontWeight: FontWeight.w700)),
            ),
            if (canal != null) ...[
              const SizedBox(width: 4),
              const Icon(Icons.open_in_new, size: 12, color: Cores.fraco),
            ],
          ]),
        ),
        if (canal != null)
          Text(
            '${compacto(canal.inscritos)} inscritos · ${canal.totalVideos} vídeos · ${canal.diasDeCanal}d de canal',
            style: const TextStyle(fontSize: 11, color: Cores.fraco),
          ),
        const SizedBox(height: 6),
        Text(c.motivo, style: const TextStyle(fontSize: 12, color: Cores.texto, height: 1.4)),
        if (c.oQueCopiar.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('O que usar: ${c.oQueCopiar}', style: TextStyle(fontSize: 12, color: cor, height: 1.4)),
        ],
      ]),
    );
  }

  Widget _lista(List<String> itens, {bool numerada = false, IconData icone = Icons.chevron_right, Color? cor}) =>
      Column(children: [
        for (var i = 0; i < itens.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 22,
                child: numerada
                    ? Text('${i + 1}.', style: const TextStyle(fontSize: 13, color: Cores.azul))
                    : Icon(icone, size: 15, color: cor ?? Cores.fraco),
              ),
              Expanded(child: Text(itens[i], style: const TextStyle(fontSize: 13, color: Cores.texto, height: 1.4))),
            ]),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final e = estudo;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 74,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: _cor.withAlpha(25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _cor.withAlpha(120)),
          ),
          child: Column(children: [
            Text('${e.nota}/10', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _cor)),
            const SizedBox(height: 2),
            Text(e.veredito.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, letterSpacing: 1, color: _cor, fontWeight: FontWeight.w700)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.resumo, style: const TextStyle(fontSize: 14, color: Cores.texto, height: 1.5)),
            if (e.saturacao.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Concorrência: ${e.saturacao}', style: const TextStyle(fontSize: 12, color: Cores.fraco, height: 1.4)),
            ],
          ]),
        ),
      ]),
      _rotulo('Oportunidades reais (canais novos/pequenos que provam que dá para entrar)'),
      if (e.oportunidades.isEmpty)
        const Text('Nenhum canal novo ou pequeno está se destacando nesta busca.',
            style: TextStyle(fontSize: 13, color: Cores.laranja))
      else
        GradeResponsiva(larguraMin: 260, espaco: 10, filhos: [
          for (final c in e.oportunidades) _cartaoCanal(context, c, Cores.verde),
        ]),
      if (e.consolidados.isNotEmpty) ...[
        _rotulo('Já consolidados (realidade, não potencial)'),
        GradeResponsiva(larguraMin: 260, espaco: 10, filhos: [
          for (final c in e.consolidados) _cartaoCanal(context, c, Cores.vermelho),
        ]),
      ],
      if (e.brechas.isNotEmpty) ...[
        _rotulo('Brechas no nicho'),
        GradeResponsiva(larguraMin: 260, espaco: 10, filhos: [
          for (final b in e.brechas)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Cores.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Cores.borda),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.ideia, style: const TextStyle(fontSize: 13, color: Cores.texto, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(b.evidencia, style: const TextStyle(fontSize: 12, color: Cores.fraco, height: 1.4)),
              ]),
            ),
        ]),
      ],
      if (e.comoEntrar.isNotEmpty) ...[
        _rotulo('Como entrar (primeiros 30 vídeos)'),
        _lista(e.comoEntrar, numerada: true),
      ],
      if (e.riscos.isNotEmpty) ...[
        _rotulo('Riscos'),
        _lista(e.riscos, icone: Icons.warning_amber_rounded, cor: Cores.laranja),
      ],
    ]);
  }
}
