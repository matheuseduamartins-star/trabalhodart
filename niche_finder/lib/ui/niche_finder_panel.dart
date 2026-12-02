import 'package:flutter/material.dart';

import '../analise.dart';
import '../estado.dart';
import '../models.dart';
import '../services/dados_demo.dart';
import '../services/gemini.dart';
import '../services/ia_nicho.dart';
import '../services/youtube_service.dart';
import 'componentes.dart';
import 'estudo_nicho_ia.dart';

/// Painel da esquerda: procura canais com potencial em um nicho.
class NicheFinderPanel extends StatefulWidget {
  const NicheFinderPanel({super.key, required this.service});

  /// null = modo demonstração (dados de exemplo).
  final YouTubeService? service;

  @override
  State<NicheFinderPanel> createState() => _NicheFinderPanelState();
}

class _NicheFinderPanelState extends State<NicheFinderPanel> {
  final _termo = TextEditingController(text: 'história para dormir');
  int _dias = 30;
  bool _carregando = false;
  String? _erro;
  List<Canal> _canais = [];
  List<Video> _videos = [];
  Categoria _aba = Categoria.explodindo;

  // Estudo da IA (feito para a busca atual)
  bool _estudando = false;
  String _avisoEstudo = '';
  String? _erroEstudo;
  EstudoNicho? _estudo;
  String _termoBuscado = '';

  Future<void> _estudar() async {
    final ia = iaAtual();
    if (ia == null) return;
    final canais = _canais;
    setState(() {
      _estudando = true;
      _erroEstudo = null;
      _avisoEstudo = '';
    });
    try {
      final e = await estudarNicho(
        ia,
        termo: _termoBuscado,
        dias: _dias,
        canais: canais,
        videos: _videos,
        aviso: (t) {
          if (mounted) setState(() => _avisoEstudo = t);
        },
      );
      if (mounted && identical(canais, _canais)) setState(() => _estudo = e);
    } on ErroIA catch (e) {
      if (mounted) setState(() => _erroEstudo = e.mensagem);
    } catch (e) {
      if (mounted) setState(() => _erroEstudo = 'Não foi possível falar com a IA agora ($e).');
    } finally {
      if (mounted) setState(() => _estudando = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _termo.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final termo = _termo.text.trim();
    if (termo.isEmpty) return;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final service = widget.service;
      final r = service == null
          ? gerarDemo(termo, dias: _dias)
          : await service.buscar(termo: termo, dias: _dias);
      if (!mounted) return;
      setState(() {
        _canais = r.canais;
        _videos = r.videos;
        _termoBuscado = termo;
        _estudo = null;
        _erroEstudo = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.toString());
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final resumo = resumir(_canais);
    final lista = _canais.where((c) => c.categoria == _aba).toList()
      ..sort((a, b) => b.viewsPorMes.compareTo(a.viewsPorMes));

    return Painel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CabecalhoPainel(
            icone: Icons.travel_explore,
            titulo: 'Niche Finder',
            subtitulo: 'Mapa de Oportunidades',
            pontoVerde: true,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Cores.borda),
              ),
              child: Text.rich(TextSpan(children: [
                TextSpan(
                    text: '${resumo.canais} ',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: Cores.texto)),
                const TextSpan(text: 'canais · ', style: TextStyle(color: Cores.fraco)),
                TextSpan(
                    text: '${resumo.oportunidades} oportunidades',
                    style: const TextStyle(color: Cores.verde)),
              ]), style: const TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: CampoBusca(
                controller: _termo,
                onBuscar: _buscar,
                dica: 'Nicho (ex.: true crime, história para dormir)',
              ),
            ),
            const SizedBox(width: 8),
            SeletorPeriodo(
              dias: _dias,
              onMudar: (d) {
                setState(() => _dias = d);
                _buscar();
              },
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _carregando ? null : _buscar, child: const Text('Buscar')),
          ]),
          const SizedBox(height: 16),
          GradeResponsiva(larguraMin: 150, filhos: [
            StatCard(valor: '${resumo.canais}', rotulo: 'canais analisados'),
            StatCard(valor: '${resumo.oportunidades}', rotulo: 'oportunidades'),
            StatCard(
              valor: '${resumo.pctEmAlta.toStringAsFixed(0)}%',
              rotulo: 'canais em alta',
              cor: Cores.verde,
              icone: Icons.trending_up,
            ),
            StatCard(
              valor: resumo.competicao,
              rotulo: 'competição (mediana ${compacto(resumo.medianaInscritos)} inscr.)',
              cor: Cores.azul,
              icone: Icons.shield_outlined,
            ),
          ]),
          const SizedBox(height: 16),
          PainelEstudoNicho(
            carregando: _estudando,
            aviso: _avisoEstudo,
            erro: _erroEstudo,
            estudo: _estudo,
            canais: _canais,
            onGerar: _estudar,
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in Categoria.values)
              Pilula(
                texto: c.nome,
                icone: c.icone,
                cor: c.cor,
                ativo: c == _aba,
                contador: _canais.where((x) => x.categoria == c).length,
                dica: c.criterio,
                onTap: () => setState(() => _aba = c),
              ),
          ]),
          const SizedBox(height: 16),
          if (_carregando || _erro != null || lista.isEmpty)
            EstadoLista(
              carregando: _carregando,
              erro: _erro,
              vazio: 'Nenhum canal novo ou pequeno em "${_aba.nome}" para esse nicho.\n'
                  'Canais com ${compacto(limiteConsolidado)}+ inscritos ou $limiteVideosConsolidado+ vídeos '
                  'não entram nas abas: já são consolidados.',
            )
          else
            GradeResponsiva(
              larguraMin: 270,
              filhos: [for (final c in lista) CartaoCanal(canal: c)],
            ),
        ],
      ),
    );
  }
}

class CartaoCanal extends StatelessWidget {
  const CartaoCanal({super.key, required this.canal});
  final Canal canal;

  @override
  Widget build(BuildContext context) {
    final cat = canal.categoria!;
    final cor = cat.cor;

    Widget numero(String valor, String rotulo, {Color cor = Cores.texto}) => Expanded(
          child: Column(children: [
            Text(valor, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: cor)),
            const SizedBox(height: 2),
            Text(rotulo, style: const TextStyle(fontSize: 9, color: Cores.fraco, letterSpacing: .5)),
          ]),
        );

    return Container(
      decoration: BoxDecoration(
        color: Cores.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Cores.borda),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: () => abrirNoYouTube(context, demo: canal.ehDemo, url: canal.url),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(height: 3, color: cor),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: cor.withAlpha(60),
                    backgroundImage:
                        canal.avatarUrl.isEmpty ? null : NetworkImage(canal.avatarUrl),
                    child: canal.avatarUrl.isEmpty
                        ? Text(canal.nome.isEmpty ? '?' : canal.nome[0].toUpperCase(),
                            style: const TextStyle(color: Colors.white))
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text(canal.nome,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 14, color: Cores.texto)),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.open_in_new, size: 12, color: Cores.fraco),
                      ]),
                      Text(
                          '${canal.pais.isEmpty ? 'País não informado' : canal.pais} · ${canal.ehDemo ? 'canal de exemplo' : 'abrir no YouTube'}',
                          style: const TextStyle(fontSize: 11, color: Cores.fraco)),
                    ]),
                  ),
                  Selo(texto: cat.nome, cor: cor),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Miniatura(
                        url: i < canal.videos.length ? canal.videos[i].thumbnailUrl : '',
                        semente: canal.id.hashCode + i,
                        rotulo: i < canal.videos.length ? compacto(canal.videos[i].views) : null,
                      ),
                    ),
                  ],
                ]),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Cores.borda),
                  ),
                  child: Row(children: [
                    numero(compacto(canal.inscritos), 'INSCRITOS'),
                    numero(compacto(canal.views), 'VIEWS'),
                    numero('${canal.totalVideos}', 'VÍDEOS'),
                    numero(compacto(canal.viewsPorVideo), 'VIEWS/VÍDEO', cor: Cores.verde),
                  ]),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  const Icon(Icons.calendar_today_outlined, size: 13, color: Cores.fraco),
                  const SizedBox(width: 6),
                  Text('${canal.diasDeCanal}d de canal · ${compacto(canal.viewsPorMes)}/mês',
                      style: const TextStyle(fontSize: 11, color: Cores.fraco)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
