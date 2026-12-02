import 'package:flutter/material.dart';

import '../estado.dart';
import '../models.dart';
import '../services/dobra_nicho.dart';
import '../services/gemini.dart';
import '../services/ia_canal_novo.dart';
import '../services/ia_dobra.dart';
import '../services/tradutor.dart';
import 'barra_topo.dart';
import 'componentes.dart';

/// Página 2: Dobra de Nicho. Analisa um canal de referência e mostra para onde escalar.
class PaginaDobraNicho extends StatefulWidget {
  const PaginaDobraNicho({super.key});

  @override
  State<PaginaDobraNicho> createState() => _PaginaDobraNichoState();
}

class _PaginaDobraNichoState extends State<PaginaDobraNicho> {
  final _entrada = TextEditingController();
  bool _carregando = false;
  String _etapa = '';
  String? _erro;
  AnaliseCanal? _analise;
  TraducaoCanal? _traducao;

  /// Canal ainda sem vídeos: a análise vem dos concorrentes do nicho (só com IA).
  Canal? _canalNovo;

  // IA (Gemini)
  final _foco = TextEditingController();
  bool _carregandoIA = false;
  String? _erroIA;
  String _avisoIA = '';
  ResultadoIA? _ia;

  @override
  void dispose() {
    _entrada.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _gerarIA() async {
    final a = _analise;
    final novo = _canalNovo;
    final ia = iaAtual();
    if ((a == null && novo == null) || ia == null) return;
    setState(() {
      _carregandoIA = true;
      _erroIA = null;
      _avisoIA = '';
    });
    try {
      void aviso(String t) {
        if (mounted) setState(() => _avisoIA = t);
      }

      final r = novo != null
          ? await analisarCanalNovo(ia, novo, foco: _foco.text, youtube: servicoAtual(), aviso: aviso)
          : await analisarComIA(ia, a!, foco: _foco.text, youtube: servicoAtual(), aviso: aviso);
      if (mounted && identical(a, _analise) && identical(novo, _canalNovo)) setState(() => _ia = r);
    } on ErroIA catch (e) {
      if (mounted) setState(() => _erroIA = e.mensagem);
    } catch (e) {
      if (mounted) setState(() => _erroIA = 'Não foi possível falar com a IA agora ($e).');
    } finally {
      if (mounted) setState(() => _carregandoIA = false);
    }
  }

  Future<void> _analisar() async {
    final texto = _entrada.text.trim();
    if (texto.isEmpty) {
      setState(() => _erro = 'Cole o link de um canal do YouTube, um @handle ou o ID.');
      return;
    }
    setState(() {
      _carregando = true;
      _etapa = 'Lendo os vídeos do canal…';
      _erro = null;
    });
    try {
      final service = servicoAtual();
      final dados = service == null ? gerarCanalDemo(texto) : await service.buscarCanal(texto);
      if (dados.videos.isEmpty) {
        // Canal novo: sem vídeos para medir, a IA estuda o nicho pelos concorrentes.
        if (!mounted) return;
        setState(() {
          _canalNovo = dados.canal;
          _analise = null;
          _traducao = null;
          _ia = null;
          _erroIA = null;
        });
        _gerarIA();
        return;
      }

      // Títulos em outro idioma são traduzidos para português antes da análise.
      if (mounted) setState(() => _etapa = 'Traduzindo os títulos…');
      final traducao = service == null
          ? TraducaoCanal(dados: dados, idioma: 'pt')
          : await traduzirCanal(dados);

      final analise = analisarCanal(traducao.dados, idiomaOriginal: traducao.idioma);
      if (!mounted) return;
      setState(() {
        _analise = analise;
        _traducao = traducao;
        _canalNovo = null;
        _ia = null;
        _erroIA = null;
      });
      _gerarIA();
    } catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _analise;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BarraTopo(
                icone: Icons.account_tree_outlined,
                titulo: 'Dobra de Nicho',
                subtitulo: 'O grafo de oportunidades do canal: subnichos, novas visões, dobras e '
                    'adaptações a partir do que realmente performou.',
              ),
              const SizedBox(height: 30),
              _hero(),
              const SizedBox(height: 30),
              if (_carregando)
                Column(children: [
                  const EstadoLista(carregando: true, vazio: ''),
                  Text(_etapa, style: const TextStyle(color: Cores.fraco)),
                ])
              else if (_canalNovo != null) ...[
                _CabecalhoCanalNovo(canal: _canalNovo!),
                const SizedBox(height: 20),
                ValueListenableBuilder<String>(
                  valueListenable: chaveGemini,
                  builder: (_, chave, __) => _PainelIA(
                    ligada: chave.isNotEmpty,
                    canalNovo: true,
                    carregando: _carregandoIA,
                    aviso: _avisoIA,
                    erro: _erroIA,
                    resultado: _ia,
                    foco: _foco,
                    onGerar: _gerarIA,
                  ),
                ),
                if (_ia != null) ...[
                  const SizedBox(height: 20),
                  _SecaoConcorrentes(ia: _ia!),
                  const SizedBox(height: 20),
                  _SecaoDnaIA(analise: null, ia: _ia!),
                  const SizedBox(height: 20),
                  _SecaoIdeiasIA(ia: _ia!),
                  const SizedBox(height: 20),
                  _SecaoDobrasIA(ia: _ia!),
                  const SizedBox(height: 20),
                  _SecaoAdaptacaoIA(ia: _ia!),
                ],
              ]
              else if (a == null)
                const _ComoFunciona()
              else ...[
                _CabecalhoCanal(analise: a, traducao: _traducao),
                const SizedBox(height: 20),
                ValueListenableBuilder<String>(
                  valueListenable: chaveGemini,
                  builder: (_, chave, __) => _PainelIA(
                    ligada: chave.isNotEmpty,
                    carregando: _carregandoIA,
                    aviso: _avisoIA,
                    erro: _erroIA,
                    resultado: _ia,
                    foco: _foco,
                    onGerar: _gerarIA,
                  ),
                ),
                const SizedBox(height: 20),
                if (_ia != null) ...[
                  _SecaoDnaIA(analise: a, ia: _ia!),
                  const SizedBox(height: 20),
                  _SecaoIdeiasIA(ia: _ia!),
                  const SizedBox(height: 20),
                  _SecaoDobrasIA(ia: _ia!),
                  const SizedBox(height: 20),
                  _SecaoAdaptacaoIA(ia: _ia!),
                ] else if (!_carregandoIA) ...[
                  _SecaoDna(analise: a),
                  const SizedBox(height: 20),
                  _SecaoIdeias(analise: a),
                  const SizedBox(height: 20),
                  _SecaoDobras(analise: a),
                  const SizedBox(height: 20),
                  _SecaoAdaptacao(analise: a),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero() {
    return Column(children: [
      const IconeGrande(icone: Icons.account_tree_outlined),
      const SizedBox(height: 20),
      const Text('Descubra pra onde escalar seu canal',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Cores.texto)),
      const SizedBox(height: 10),
      const Text(
        'Cole um canal de referência. A gente lê o que fez os vídeos vencerem e desenha um mapa de\n'
        'oportunidades: subnichos pra aprofundar, dobras pra outros nichos e adaptação de mercado.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: Cores.fraco, height: 1.6),
      ),
      const SizedBox(height: 24),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Row(children: [
          Expanded(
            child: CampoBusca(
              controller: _entrada,
              onBuscar: _analisar,
              dica: 'Cole o link de um canal do YouTube ou o ID',
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _carregando ? null : _analisar,
              icon: const Icon(Icons.search, size: 18),
              label: const Text('Analisar  →'),
            ),
          ),
        ]),
      ),
      if (_erro != null) ...[
        const SizedBox(height: 12),
        Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Cores.vermelho)),
      ],
      ValueListenableBuilder<String>(
        valueListenable: chaveApi,
        builder: (_, chave, __) => chave.isEmpty
            ? const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Modo demo: qualquer texto gera um canal fictício de temas. '
                  'Com "romance", gera um canal de histórias narradas. Com "novo", um canal sem vídeos.',
                  style: TextStyle(fontSize: 12, color: Cores.laranja),
                ),
              )
            : const SizedBox.shrink(),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------

class _ComoFunciona extends StatelessWidget {
  const _ComoFunciona();

  @override
  Widget build(BuildContext context) {
    Widget cartao(IconData icone, String titulo, String texto) => Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Cores.painel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Cores.borda),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Cores.azul.withAlpha(25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Cores.azul.withAlpha(70)),
              ),
              child: Icon(icone, color: Cores.azul, size: 20),
            ),
            const SizedBox(height: 18),
            Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, color: Cores.texto)),
            const SizedBox(height: 6),
            Text(texto, style: const TextStyle(fontSize: 13, color: Cores.fraco, height: 1.4)),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('COMO FUNCIONA',
          style: TextStyle(fontSize: 11, letterSpacing: 1.5, color: Cores.fraco)),
      const SizedBox(height: 12),
      GradeResponsiva(larguraMin: 240, espaco: 16, filhos: [
        cartao(Icons.auto_awesome_outlined, 'DNA do canal',
            'Isolamos o que fez os outliers vencerem, não a média do canal.'),
        cartao(Icons.lightbulb_outline, 'Mar de Ideias',
            'Subnichos, microtemas e novas visões dentro do mesmo público.'),
        cartao(Icons.account_tree_outlined, 'Dobra de Nicho',
            'O formato vencedor aplicado a nichos totalmente diferentes.'),
        cartao(Icons.public, 'Adaptação de mercado',
            'A fórmula vencedora re-ancorada em referências culturais reais de outro mercado, não tradução.'),
      ]),
    ]);
  }
}

class _Secao extends StatelessWidget {
  const _Secao({required this.icone, required this.titulo, required this.subtitulo, required this.filhos});
  final IconData icone;
  final String titulo;
  final String subtitulo;
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) {
    return Painel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CabecalhoPainel(icone: icone, titulo: titulo, subtitulo: subtitulo),
        const SizedBox(height: 18),
        ...filhos,
      ]),
    );
  }
}

Widget _rotulo(String texto) => Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 4),
      child: Text(texto.toUpperCase(),
          style: const TextStyle(fontSize: 11, letterSpacing: 1.2, color: Cores.fraco)),
    );

Widget _chips(List<String> textos, {Color cor = Cores.azul}) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final t in textos) Selo(texto: t, cor: cor)],
    );

String _x(double v) => '${v.toStringAsFixed(1)}x';

Widget _tipoCanal(AnaliseCanal a) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Cores.roxo.withAlpha(20),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Cores.roxo.withAlpha(80)),
      ),
      child: Row(children: [
        Icon(a.narrativo ? Icons.menu_book_outlined : Icons.topic_outlined, size: 16, color: Cores.roxo),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            a.narrativo
                ? 'Canal de HISTÓRIAS NARRADAS: os títulos são cenas com reviravolta. '
                    'O app mantém o gancho e troca personagens e cenários.'
                : 'Canal de TEMAS: os títulos falam de um assunto. '
                    'O app mantém o formato do título e troca o assunto.',
            style: const TextStyle(fontSize: 12, color: Cores.texto),
          ),
        ),
      ]),
    );

Widget _vazio(String texto) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(texto, style: const TextStyle(fontSize: 13, color: Cores.fraco)),
    );

Widget _cartaoTexto({required Widget topo, required String titulo, String? rodape}) => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Cores.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Cores.borda),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        topo,
        const SizedBox(height: 8),
        Text(titulo, style: const TextStyle(fontSize: 14, color: Cores.texto, fontWeight: FontWeight.w600)),
        if (rodape != null) ...[
          const SizedBox(height: 6),
          Text(rodape, style: const TextStyle(fontSize: 11, color: Cores.fraco, height: 1.4)),
        ],
      ]),
    );

class _CabecalhoCanal extends StatelessWidget {
  const _CabecalhoCanal({required this.analise, required this.traducao});
  final AnaliseCanal analise;
  final TraducaoCanal? traducao;

  @override
  Widget build(BuildContext context) {
    final c = analise.canal;
    final t = traducao;
    return Painel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: Cores.azul.withAlpha(60),
            backgroundImage: c.avatarUrl.isEmpty ? null : NetworkImage(c.avatarUrl),
            child: c.avatarUrl.isEmpty
                ? Text(c.nome.isEmpty ? '?' : c.nome[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 20))
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.nome,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Cores.texto)),
              Text(
                c.ehDemo
                    ? 'Canal fictício gerado para demonstração'
                    : '${c.pais.isEmpty ? 'País não informado' : c.pais} · ${c.diasDeCanal} dias de canal',
                style: TextStyle(fontSize: 12, color: c.ehDemo ? Cores.laranja : Cores.fraco),
              ),
            ]),
          ),
          OutlinedButton.icon(
            onPressed: () => abrirNoYouTube(context, demo: c.ehDemo, url: c.url),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Abrir no YouTube'),
          ),
        ]),
        if (t != null && (t.traduzido || t.aviso != null)) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: (t.aviso != null ? Cores.laranja : Cores.azul).withAlpha(20),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: (t.aviso != null ? Cores.laranja : Cores.azul).withAlpha(80)),
            ),
            child: Row(children: [
              Icon(Icons.translate, size: 16, color: t.aviso != null ? Cores.laranja : Cores.azul),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.aviso ??
                      'Os títulos deste canal estão em ${nomeIdioma(t.idioma)} e foram traduzidos '
                          'automaticamente para português (Google Tradutor). Passe o mouse num vídeo '
                          'para ver o título original.',
                  style: const TextStyle(fontSize: 12, color: Cores.texto),
                ),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 18),
        GradeResponsiva(larguraMin: 150, filhos: [
          StatCard(valor: compacto(c.inscritos), rotulo: 'inscritos'),
          StatCard(valor: '${analise.videos.length}', rotulo: 'vídeos analisados (mais recentes)'),
          StatCard(valor: compacto(analise.medianaViews), rotulo: 'mediana de views'),
          StatCard(
            valor: '${analise.outliers.length}',
            rotulo: 'outliers (2x+ a mediana)',
            cor: Cores.verde,
            icone: Icons.local_fire_department_outlined,
          ),
        ]),
      ]),
    );
  }
}

class _ChipTema extends StatelessWidget {
  const _ChipTema({required this.tema, required this.cor});
  final Tema tema;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final n = tema.videos.length;
    return Tooltip(
      message: 'Média das views dos $n vídeo${n > 1 ? 's' : ''} com "${tema.nome}" '
          '÷ mediana do canal',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cor.withAlpha(25),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cor.withAlpha(120)),
        ),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: tema.nome, style: const TextStyle(color: Cores.texto, fontWeight: FontWeight.w600)),
          TextSpan(text: '  ${_x(tema.vezesMediana)}', style: TextStyle(color: cor, fontWeight: FontWeight.w700)),
          TextSpan(text: ' · $n vídeo${n > 1 ? 's' : ''}', style: const TextStyle(color: Cores.fraco)),
        ]), style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}

class _SecaoDna extends StatelessWidget {
  const _SecaoDna({required this.analise});
  final AnaliseCanal analise;

  @override
  Widget build(BuildContext context) {
    const estiloCab = TextStyle(fontSize: 11, color: Cores.fraco, letterSpacing: .5);
    return _Secao(
      icone: Icons.auto_awesome_outlined,
      titulo: 'DNA do canal',
      subtitulo: 'O que os vídeos que estouraram têm de diferente dos outros.',
      filhos: [
        _tipoCanal(analise),
        const SizedBox(height: 16),
        _rotulo(analise.narrativo
            ? 'Elementos da história que mais performam (views ÷ mediana, 2+ vídeos)'
            : 'Temas que mais performam (views ÷ mediana do canal, 2+ vídeos)'),
        if (analise.temasFortes.isEmpty)
          _vazio('Nenhum tema se repete o bastante nos títulos para comparar.')
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in analise.temasFortes) _ChipTema(tema: t, cor: Cores.verde),
          ]),
        if (analise.temasFracos.isNotEmpty) ...[
          const SizedBox(height: 14),
          _rotulo('Temas abaixo da média (evite ou mude o ângulo)'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in analise.temasFracos) _ChipTema(tema: t, cor: Cores.vermelho),
          ]),
        ],
        const SizedBox(height: 18),
        _rotulo('Padrões'),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Cores.borda),
          ),
          child: Column(children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                Expanded(flex: 3, child: Text('PADRÃO', style: estiloCab)),
                Expanded(flex: 2, child: Text('OUTLIERS', style: estiloCab)),
                Expanded(flex: 2, child: Text('RESTO', style: estiloCab)),
                Expanded(flex: 6, child: Text('O QUE ISSO DIZ', style: estiloCab)),
              ]),
            ),
            for (final i in analise.dna)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: Cores.borda))),
                child: Row(children: [
                  Expanded(
                      flex: 3,
                      child: Text(i.titulo, style: const TextStyle(fontSize: 13, color: Cores.texto))),
                  Expanded(
                      flex: 2,
                      child: Text(i.outliers,
                          style: const TextStyle(
                              fontSize: 13, color: Cores.verde, fontWeight: FontWeight.w600))),
                  Expanded(
                      flex: 2, child: Text(i.resto, style: const TextStyle(fontSize: 13, color: Cores.fraco))),
                  Expanded(
                      flex: 6,
                      child: Text(i.conclusao, style: const TextStyle(fontSize: 13, color: Cores.texto))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 18),
        _rotulo('Vídeos que estouraram'),
        GradeResponsiva(larguraMin: 300, filhos: [
          for (final v in analise.outliers.take(6)) _CartaoOutlier(video: v, vezes: analise.vezesMediana(v)),
        ]),
      ],
    );
  }
}

class _CartaoOutlier extends StatelessWidget {
  const _CartaoOutlier({required this.video, required this.vezes, this.rotulo = 'a mediana', this.canal});
  final Video video;
  final double vezes;
  final String rotulo;
  final String? canal; // nome do canal (vídeos de concorrentes)

  @override
  Widget build(BuildContext context) {
    final cartao = InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => abrirNoYouTube(context, demo: video.ehDemo, url: video.url),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 110,
          child: Miniatura(url: video.thumbnailUrl, semente: video.id.hashCode, rotulo: compacto(video.views)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(video.titulo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Cores.texto)),
            const SizedBox(height: 4),
            if (canal != null)
              Text(canal!, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Cores.fraco)),
            Text('${vezes.toStringAsFixed(1)}x $rotulo',
                style: const TextStyle(fontSize: 12, color: Cores.verde, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
    return video.foiTraduzido ? Tooltip(message: 'Original: ${video.tituloOriginal}', child: cartao) : cartao;
  }
}

class _SecaoIdeias extends StatelessWidget {
  const _SecaoIdeias({required this.analise});
  final AnaliseCanal analise;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      icone: Icons.lightbulb_outline,
      titulo: 'Mar de Ideias',
      subtitulo: analise.narrativo
          ? 'Ganchos que já estouraram no canal com um personagem ou cenário trocado.'
          : 'Formatos que já estouraram no canal aplicados a temas fortes que ainda não usaram esse formato.',
      filhos: [
        _rotulo('Subnichos para aprofundar'),
        if (analise.temasFortes.isEmpty)
          _vazio('Sem temas repetidos suficientes.')
        else
          _chips([for (final t in analise.temasFortes.take(8)) t.nome]),
        const SizedBox(height: 18),
        _rotulo('Ideias de vídeo'),
        if (analise.ideias.isEmpty)
          _vazio('Não deu para separar formato e tema nos títulos deste canal.')
        else
          GradeResponsiva(larguraMin: 300, espaco: 10, filhos: [
            for (final i in analise.ideias)
              _cartaoTexto(
                topo: const Icon(Icons.lightbulb_outline, size: 16, color: Cores.azul),
                titulo: i.titulo,
                rodape: i.motivo,
              ),
          ]),
      ],
    );
  }
}

class _SecaoDobras extends StatelessWidget {
  const _SecaoDobras({required this.analise});
  final AnaliseCanal analise;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      icone: Icons.account_tree_outlined,
      titulo: 'Dobra de Nicho',
      subtitulo: 'O formato vencedor aplicado a nichos totalmente diferentes.',
      filhos: [
        _rotulo(analise.narrativo
            ? 'Ganchos vencedores e como foram montados'
            : 'Formatos vencedores (títulos que estouraram com o tema trocado)'),
        if (analise.formatos.isEmpty)
          _vazio('Não deu para separar formato e tema nos títulos deste canal.')
        else
          for (final f in analise.formatos)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Cores.azul.withAlpha(18),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Cores.azul.withAlpha(60)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.modelo,
                          style: const TextStyle(
                              fontSize: 13, color: Cores.texto, fontWeight: FontWeight.w600)),
                      if (!analise.narrativo) ...[
                        const SizedBox(height: 3),
                        Text('de: ${f.origem.titulo}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: Cores.fraco)),
                      ],
                      if (f.estrutura.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final e in f.estrutura) Selo(texto: e, cor: Cores.roxo),
                        ]),
                      ],
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Text(_x(f.vezesMediana),
                      style: const TextStyle(color: Cores.verde, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
        if (analise.dobras.isEmpty && analise.narrativo)
          _vazio('Não encontrei personagens conhecidos (duque, rei, princesa…) para levar a outros nichos. '
              'Use a estrutura dos ganchos acima como modelo.'),
        if (analise.dobras.isNotEmpty) ...[
          const SizedBox(height: 12),
          _rotulo('O mesmo formato em outros nichos'),
          GradeResponsiva(larguraMin: 260, espaco: 10, filhos: [
            for (final d in analise.dobras)
              _cartaoTexto(
                topo: Selo(texto: d.nicho, cor: Cores.roxo),
                titulo: d.titulo,
                rodape: [
                  if (d.trocas.isNotEmpty) 'Trocas: ${d.trocas.join(', ')}',
                  '${analise.narrativo ? 'Gancho' : 'Formato'} que fez ${_x(d.formato.vezesMediana)} a mediana',
                ].join('\n'),
              ),
          ]),
        ],
      ],
    );
  }
}

class _SecaoAdaptacao extends StatelessWidget {
  const _SecaoAdaptacao({required this.analise});
  final AnaliseCanal analise;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      icone: Icons.public,
      titulo: 'Adaptação de mercado',
      subtitulo: 'Re-ancore a fórmula em referências culturais do outro país. Não é só traduzir.',
      filhos: [
        if (analise.adaptacoes.isEmpty)
          _vazio(analise.narrativo
              ? 'Não encontrei personagens ou cenários conhecidos (duque, rei, baile…) para adaptar.'
              : 'Sem formatos vencedores para adaptar.')
        else
          GradeResponsiva(larguraMin: 300, espaco: 12, filhos: [
            for (final m in analise.adaptacoes)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Cores.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Cores.borda),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.flag_outlined, size: 16, color: Cores.laranja),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(m.mercado,
                          style: const TextStyle(fontWeight: FontWeight.w700, color: Cores.texto)),
                    ),
                    Selo(texto: m.idioma.toUpperCase(), cor: Cores.laranja),
                  ]),
                  const SizedBox(height: 12),
                  _rotulo(analise.narrativo ? 'Trocas de cenário' : 'Referências locais'),
                  _chips(m.referencias, cor: Cores.laranja),
                  const SizedBox(height: 12),
                  _rotulo('Exemplos (traduza e narre no idioma local)'),
                  for (final t in m.titulos)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('• $t', style: const TextStyle(fontSize: 13, color: Cores.texto)),
                    ),
                ]),
              ),
          ]),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Seções feitas pela IA
// ---------------------------------------------------------------------------

class _PainelIA extends StatelessWidget {
  const _PainelIA({
    required this.ligada,
    this.canalNovo = false,
    required this.carregando,
    required this.aviso,
    required this.erro,
    required this.resultado,
    required this.foco,
    required this.onGerar,
  });
  final bool ligada;
  final bool canalNovo;
  final bool carregando;
  final String aviso;
  final String? erro;
  final ResultadoIA? resultado;
  final TextEditingController foco;
  final VoidCallback onGerar;

  @override
  Widget build(BuildContext context) {
    Widget caixa(Color cor, List<Widget> filhos) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cor.withAlpha(18),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cor.withAlpha(90)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: filhos),
        );

    if (!ligada) {
      return caixa(Cores.roxo, [
        Row(children: [
          const Icon(Icons.auto_awesome, color: Cores.roxo, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              canalNovo
                  ? 'Este canal ainda não tem vídeos, então não há números dele para analisar. Ligue a IA '
                      '(Gemini, grátis) para ela descobrir o nicho, estudar os concorrentes no YouTube e '
                      'planejar os primeiros vídeos.'
                  : 'Análise feita só por regras. Ligue a IA (Gemini, grátis) para ela ler as histórias dos títulos '
                      'e criar ideias, dobras e adaptações sob medida para este canal.',
              style: const TextStyle(fontSize: 13, color: Cores.texto, height: 1.4),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: () async {
              await configurarChaveIA(context);
              if (chaveGemini.value.isNotEmpty) onGerar();
            },
            icon: const Icon(Icons.auto_awesome, size: 16),
            label: const Text('Ligar IA'),
          ),
        ]),
      ]);
    }

    return caixa(erro != null ? Cores.laranja : Cores.roxo, [
      Row(children: [
        Icon(erro != null ? Icons.error_outline : Icons.auto_awesome,
            color: erro != null ? Cores.laranja : Cores.roxo, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            carregando
                ? (aviso.isNotEmpty ? aviso : 'A IA está lendo os títulos e montando a análise… (as 3 etapas levam de 30 segundos a 2 minutos)')
                : erro != null
                    ? (canalNovo ? erro! : '$erro\nEnquanto isso, abaixo está a análise feita por regras.')
                    : resultado == null
                        ? 'IA ligada. Clique em "Gerar" para a IA analisar este canal.'
                        : canalNovo
                            ? 'Análise feita por IA (${resultado!.modelo}) com vídeos de concorrentes do nicho. '
                                'Confira antes de usar: a IA pode errar.'
                            : 'Análise feita por IA (${resultado!.modelo}) com os números reais do canal. '
                                'Confira antes de usar: a IA pode errar.',
            style: const TextStyle(fontSize: 13, color: Cores.texto, height: 1.4),
          ),
        ),
        if (carregando) ...[
          const SizedBox(width: 12),
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: TextField(
            controller: foco,
            enabled: !carregando,
            onSubmitted: (_) => onGerar(),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              labelText: canalNovo
                  ? 'Sobre o que é o canal? (ajuda a IA a achar o nicho e os concorrentes)'
                  : 'Pedir algo específico à IA (opcional)',
              hintText: canalNovo
                  ? 'Ex.: histórias de traição narradas, true crime brasileiro, mistérios do Egito…'
                  : 'Ex.: ideias para shorts, foco em terror, títulos mais curtos…',
            ),
          ),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          onPressed: carregando ? null : onGerar,
          icon: const Icon(Icons.refresh, size: 16),
          label: Text(resultado == null && erro == null ? 'Gerar' : 'Gerar de novo'),
        ),
      ]),
    ]);
  }
}

Widget _seloIA() => const Selo(texto: 'IA', cor: Cores.roxo);

class _SecaoDnaIA extends StatelessWidget {
  const _SecaoDnaIA({required this.analise, required this.ia});
  final AnaliseCanal? analise; // null = canal sem vídeos (dados dos concorrentes)
  final ResultadoIA ia;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      icone: Icons.auto_awesome_outlined,
      titulo: analise == null ? 'DNA do nicho' : 'DNA do canal',
      subtitulo: analise == null
          ? 'O que os vídeos de concorrentes que mais estouraram têm em comum.'
          : 'O que os vídeos que estouraram têm de diferente dos outros.',
      filhos: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _seloIA(),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ia.resumo, style: const TextStyle(fontSize: 15, color: Cores.texto, height: 1.5)),
              if (ia.publico.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Público: ${ia.publico}',
                    style: const TextStyle(fontSize: 13, color: Cores.fraco, height: 1.4)),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        _rotulo('Padrões dos vídeos que estouraram'),
        GradeResponsiva(larguraMin: 300, espaco: 10, filhos: [
          for (final p in ia.padroes)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Cores.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Cores.borda),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.nome,
                    style: const TextStyle(fontSize: 14, color: Cores.texto, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(p.evidencia, style: const TextStyle(fontSize: 12, color: Cores.verde, height: 1.4)),
                const SizedBox(height: 6),
                Text(p.porque, style: const TextStyle(fontSize: 12, color: Cores.fraco, height: 1.4)),
              ]),
            ),
        ]),
        if (ia.anatomia.isNotEmpty) ...[
          const SizedBox(height: 18),
          _rotulo('Anatomia dos ganchos que estouraram'),
          for (final x in ia.anatomia)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Cores.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Cores.borda),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('"${x.titulo}"',
                      style: const TextStyle(fontSize: 14, color: Cores.texto, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  GradeResponsiva(larguraMin: 200, espaco: 8, filhos: [
                    _parteGancho(Icons.bolt, 'Gatilho', x.gatilho, Cores.laranja),
                    _parteGancho(Icons.compare_arrows, 'Conflito', x.conflito, Cores.vermelho),
                    _parteGancho(Icons.help_outline, 'Lacuna (por que clica)', x.lacuna, Cores.azul),
                  ]),
                  if (x.palavrasFortes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      const Text('Palavras de choque:', style: TextStyle(fontSize: 12, color: Cores.fraco)),
                      for (final p in x.palavrasFortes) Selo(texto: p, cor: Cores.roxo),
                    ]),
                  ],
                  if (x.porqueFunciona.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(x.porqueFunciona, style: const TextStyle(fontSize: 12, color: Cores.fraco, height: 1.4)),
                  ],
                ]),
              ),
            ),
        ],
        if (ia.evitar.isNotEmpty) ...[
          const SizedBox(height: 12),
          _rotulo('Evite'),
          for (final e in ia.evitar)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.block, size: 14, color: Cores.vermelho),
                const SizedBox(width: 8),
                Expanded(child: Text(e, style: const TextStyle(fontSize: 13, color: Cores.texto))),
              ]),
            ),
        ],
        if (analise != null && analise!.temasFortes.isNotEmpty) ...[
          const SizedBox(height: 18),
          _rotulo('Números: o que mais se repete nos títulos (views ÷ mediana, 2+ vídeos)'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in analise!.temasFortes) _ChipTema(tema: t, cor: Cores.verde),
            for (final t in analise!.temasFracos) _ChipTema(tema: t, cor: Cores.vermelho),
          ]),
        ],
        if (analise != null) ...[
          const SizedBox(height: 18),
          _rotulo('Vídeos que estouraram'),
          GradeResponsiva(larguraMin: 300, filhos: [
            for (final v in analise!.outliers.take(6)) _CartaoOutlier(video: v, vezes: analise!.vezesMediana(v)),
          ]),
        ],
      ],
    );
  }
}

Widget _parteGancho(IconData icone, String rotulo, String texto, Color cor) => Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cor.withAlpha(15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withAlpha(60)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icone, size: 14, color: cor),
          const SizedBox(width: 6),
          Text(rotulo.toUpperCase(), style: TextStyle(fontSize: 10, letterSpacing: 1, color: cor)),
        ]),
        const SizedBox(height: 6),
        Text(texto, style: const TextStyle(fontSize: 12, color: Cores.texto, height: 1.4)),
      ]),
    );

Color _corNota(int n) => n >= 8
    ? Cores.verde
    : n >= 6
        ? Cores.azul
        : Cores.laranja;

class _SecaoIdeiasIA extends StatelessWidget {
  const _SecaoIdeiasIA({required this.ia});
  final ResultadoIA ia;

  @override
  Widget build(BuildContext context) {
    final avaliadas = ia.ideias.any((i) => i.nota > 0);
    return _Secao(
      icone: Icons.lightbulb_outline,
      titulo: 'Mar de Ideias',
      subtitulo: avaliadas
          ? 'A IA escreveu ${ia.candidatas} ideias, avaliou cada uma com o gabarito '
              '(revelação concreta, situação nova, lacuna aberta, respeito aos dados) e ficou com as 10 melhores.'
          : 'Ideias da IA ainda sem avaliação (a etapa de seleção não respondeu).',
      filhos: [
        GradeResponsiva(larguraMin: 300, espaco: 10, filhos: [
          for (final i in ia.ideias)
            _cartaoTexto(
              topo: Row(children: [
                const Icon(Icons.lightbulb_outline, size: 16, color: Cores.azul),
                const Spacer(),
                if (i.nota > 0) Selo(texto: 'nota ${i.nota}/10', cor: _corNota(i.nota)) else _seloIA(),
              ]),
              titulo: i.titulo,
              rodape: [
                if (i.porqueBoa.isNotEmpty) i.porqueBoa,
                if (i.angulo.isNotEmpty) 'Ângulo: ${i.angulo}',
                if (i.baseadoEm.isNotEmpty) 'Base: ${i.baseadoEm}',
              ].join('\n'),
            ),
        ]),
      ],
    );
  }
}

class _SecaoDobrasIA extends StatelessWidget {
  const _SecaoDobrasIA({required this.ia});
  final ResultadoIA ia;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      icone: Icons.account_tree_outlined,
      titulo: 'Dobra de Nicho',
      subtitulo: 'A estrutura do gancho vencedor levada para nichos totalmente diferentes.',
      filhos: [
        GradeResponsiva(larguraMin: 260, espaco: 10, filhos: [
          for (final d in ia.dobras)
            _cartaoTexto(
              topo: Selo(texto: d.nicho, cor: Cores.roxo),
              titulo: d.titulo,
              rodape: d.comoAdaptar,
            ),
        ]),
      ],
    );
  }
}

class _SecaoAdaptacaoIA extends StatelessWidget {
  const _SecaoAdaptacaoIA({required this.ia});
  final ResultadoIA ia;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      icone: Icons.public,
      titulo: 'Adaptação de mercado',
      subtitulo: 'A IA muda a HISTÓRIA para cada país usando títulos reais que estouram lá.',
      filhos: [
        if (ia.adaptacoes.isEmpty)
          _vazio('A etapa de adaptação não respondeu. Clique em "Gerar de novo".')
        else
          GradeResponsiva(larguraMin: 320, espaco: 12, filhos: [
            for (final m in ia.adaptacoes) _CartaoMercado(adaptacao: m),
          ]),
      ],
    );
  }
}

class _CartaoMercado extends StatelessWidget {
  const _CartaoMercado({required this.adaptacao});
  final AdaptacaoIA adaptacao;

  @override
  Widget build(BuildContext context) {
    final m = adaptacao;
    final dados = m.dados;
    final reais = dados?.titulosReais ?? const <Video>[];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Cores.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Cores.borda),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.flag_outlined, size: 16, color: Cores.laranja),
          const SizedBox(width: 6),
          Expanded(
            child: Text(m.mercado, style: const TextStyle(fontWeight: FontWeight.w700, color: Cores.texto)),
          ),
          if (m.idioma.isNotEmpty) Selo(texto: m.idioma.toUpperCase(), cor: Cores.laranja),
        ]),
        const SizedBox(height: 8),
        Text(
          reais.isNotEmpty
              ? 'Baseado em ${reais.length} títulos reais que estouraram lá (busca: "${dados!.termoBusca}")'
              : 'Sem dados reais do país (${dados?.avisoBusca ?? 'busca indisponível'}): a IA usou só o conhecimento dela.',
          style: TextStyle(fontSize: 11, color: reais.isNotEmpty ? Cores.verde : Cores.laranja),
        ),
        const SizedBox(height: 12),
        _rotulo('Título'),
        Text(m.tituloPt, style: const TextStyle(fontSize: 14, color: Cores.texto, fontWeight: FontWeight.w600)),
        if (m.tituloLocal.isNotEmpty && m.tituloLocal != m.tituloPt) ...[
          const SizedBox(height: 6),
          SelectableText('No idioma local: ${m.tituloLocal}', style: const TextStyle(fontSize: 12, color: Cores.fraco)),
        ],
        if (m.historiaLocal.isNotEmpty) ...[
          const SizedBox(height: 12),
          _rotulo('O que muda na história'),
          Text(m.historiaLocal, style: const TextStyle(fontSize: 13, color: Cores.texto, height: 1.4)),
        ],
        if (m.referencias.isNotEmpty) ...[
          const SizedBox(height: 12),
          _rotulo('Referências locais'),
          _chips(m.referencias, cor: Cores.laranja),
        ],
        if (m.baseadoEm.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Inspirado em: ${m.baseadoEm}', style: const TextStyle(fontSize: 12, color: Cores.fraco, height: 1.4)),
        ],
        if (m.porque.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(m.porque, style: const TextStyle(fontSize: 12, color: Cores.fraco, height: 1.4)),
        ],
        if (reais.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text('Ver os títulos que estouram em ${m.mercado}',
                  style: const TextStyle(fontSize: 12, color: Cores.azul)),
              children: [
                for (var i = 0; i < reais.length; i++)
                  InkWell(
                    onTap: () => abrirNoYouTube(context, demo: false, url: reais[i].url),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                          width: 70,
                          child: Text('${reais[i].multiplicador.toStringAsFixed(1)}x inscr.',
                              style: const TextStyle(fontSize: 11, color: Cores.verde, fontWeight: FontWeight.w600)),
                        ),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(reais[i].titulo, style: const TextStyle(fontSize: 12, color: Cores.texto)),
                            if (i < dados!.titulosReaisPt.length && dados.titulosReaisPt[i] != reais[i].titulo)
                              Text(dados.titulosReaisPt[i],
                                  style: const TextStyle(fontSize: 11, color: Cores.fraco)),
                          ]),
                        ),
                        Text(compacto(reais[i].views), style: const TextStyle(fontSize: 11, color: Cores.fraco)),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Canal ainda sem vídeos
// ---------------------------------------------------------------------------

class _CabecalhoCanalNovo extends StatelessWidget {
  const _CabecalhoCanalNovo({required this.canal});
  final Canal canal;

  @override
  Widget build(BuildContext context) {
    final c = canal;
    return Painel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: Cores.azul.withAlpha(60),
            backgroundImage: c.avatarUrl.isEmpty ? null : NetworkImage(c.avatarUrl),
            child: c.avatarUrl.isEmpty
                ? Text(c.nome.isEmpty ? '?' : c.nome[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 20))
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.nome, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Cores.texto)),
              Text(
                c.ehDemo
                    ? 'Canal fictício sem vídeos, gerado para demonstração'
                    : '${c.pais.isEmpty ? 'País não informado' : c.pais} · ${c.diasDeCanal} dias de canal · '
                        '${compacto(c.inscritos)} inscritos',
                style: TextStyle(fontSize: 12, color: c.ehDemo ? Cores.laranja : Cores.fraco),
              ),
            ]),
          ),
          OutlinedButton.icon(
            onPressed: () => abrirNoYouTube(context, demo: c.ehDemo, url: c.url),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Abrir no YouTube'),
          ),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Cores.azul.withAlpha(20),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Cores.azul.withAlpha(80)),
          ),
          child: const Row(children: [
            Icon(Icons.fiber_new_outlined, size: 18, color: Cores.azul),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'CANAL NOVO: ainda não tem vídeos. A análise usa o nicho do canal e os vídeos de concorrentes que '
                'estão estourando no YouTube.',
                style: TextStyle(fontSize: 12, color: Cores.texto),
              ),
            ),
          ]),
        ),
        if (c.descricao.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Descrição do canal: ${c.descricao.trim()}',
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Cores.fraco, height: 1.4)),
        ],
      ]),
    );
  }
}

class _SecaoConcorrentes extends StatelessWidget {
  const _SecaoConcorrentes({required this.ia});
  final ResultadoIA ia;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      icone: Icons.groups_outlined,
      titulo: 'Nicho e concorrentes',
      subtitulo: 'O que a IA entendeu do canal e quem já está fazendo sucesso nesse nicho.',
      filhos: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _seloIA(),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Nicho: ${ia.nicho}',
                style: const TextStyle(fontSize: 15, color: Cores.texto, fontWeight: FontWeight.w600, height: 1.4)),
          ),
        ]),
        if (ia.termos.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Text('Buscas no YouTube:', style: TextStyle(fontSize: 12, color: Cores.fraco)),
            for (final t in ia.termos) Selo(texto: t, cor: Cores.azul),
          ]),
        ],
        if (ia.concorrentes.isNotEmpty) ...[
          const SizedBox(height: 18),
          _rotulo('Concorrentes para se inspirar'),
          GradeResponsiva(larguraMin: 280, espaco: 10, filhos: [
            for (final c in ia.concorrentes)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Cores.card,
                  borderRadius: BorderRadius.circular(10),
                  border: const Border(left: BorderSide(color: Cores.verde, width: 3)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  InkWell(
                    onTap: c.canal == null
                        ? null
                        : () => abrirNoYouTube(context, demo: c.canal!.ehDemo, url: c.canal!.url),
                    child: Row(children: [
                      Flexible(
                        child: Text(c.nome,
                            style: const TextStyle(fontSize: 13, color: Cores.texto, fontWeight: FontWeight.w700)),
                      ),
                      if (c.canal != null) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.open_in_new, size: 12, color: Cores.fraco),
                      ],
                    ]),
                  ),
                  if (c.canal != null)
                    Text(
                      '${compacto(c.canal!.inscritos)} inscritos · ${c.canal!.totalVideos} vídeos · '
                      '${c.canal!.diasDeCanal}d de canal',
                      style: const TextStyle(fontSize: 11, color: Cores.fraco),
                    ),
                  const SizedBox(height: 6),
                  Text(c.motivo, style: const TextStyle(fontSize: 12, color: Cores.texto, height: 1.4)),
                  if (c.oQueCopiar.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('O que usar: ${c.oQueCopiar}',
                        style: const TextStyle(fontSize: 12, color: Cores.verde, height: 1.4)),
                  ],
                ]),
              ),
          ]),
        ],
        if (ia.referencias.isNotEmpty) ...[
          const SizedBox(height: 18),
          _rotulo('Vídeos de concorrentes que mais estouraram (views ÷ inscritos do canal)'),
          GradeResponsiva(larguraMin: 300, filhos: [
            for (final v in ia.referencias.take(9))
              _CartaoOutlier(video: v, vezes: v.multiplicador, rotulo: 'os inscritos', canal: v.canalNome),
          ]),
        ],
      ],
    );
  }
}
