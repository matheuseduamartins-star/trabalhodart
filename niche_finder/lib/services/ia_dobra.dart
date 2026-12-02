import '../models.dart';
import 'dobra_nicho.dart';
import 'gemini.dart';
import 'tradutor.dart';
import 'youtube_service.dart';

// ============================================================================
// Dobra de Nicho com IA (Google Gemini), em 3 etapas:
//
// 1) ESTUDO: a IA lê os números e títulos do canal, explica a anatomia dos
//    ganchos que estouraram e escreve 25 ideias candidatas.
// 2) MERCADOS: o app busca no YouTube os títulos que estão estourando no mesmo
//    nicho em cada país escolhido (dados reais, não imaginação da IA).
// 3) SELEÇÃO: a IA avalia as 25 ideias com o gabarito (o que é ideia boa e o
//    que é genérica), fica com as 10 melhores e adapta o gancho para cada país
//    a partir dos títulos reais de lá.
// ============================================================================

class PadraoIA {
  PadraoIA({required this.nome, required this.evidencia, required this.porque});
  final String nome;
  final String evidencia; // números/vídeos do canal que mostram o padrão
  final String porque; // por que isso prende o público
}

/// Como um título que estourou foi montado.
class AnatomiaIA {
  AnatomiaIA({
    required this.titulo,
    required this.gatilho,
    required this.conflito,
    required this.lacuna,
    required this.palavrasFortes,
    required this.porqueFunciona,
  });
  final String titulo;
  final String gatilho; // o que faz parar de rolar a tela
  final String conflito; // quem contra quem
  final String lacuna; // o que fica em aberto (motivo do clique)
  final List<String> palavrasFortes;
  final String porqueFunciona;
}

class IdeiaIA {
  IdeiaIA({
    required this.titulo,
    required this.angulo,
    required this.baseadoEm,
    this.nota = 0,
    this.porqueBoa = '',
  });
  final String titulo;
  final String angulo;
  final String baseadoEm;
  final int nota; // 0 a 10, dada na etapa de seleção
  final String porqueBoa;
}

class DobraIA {
  DobraIA({required this.nicho, required this.titulo, required this.comoAdaptar});
  final String nicho;
  final String titulo;
  final String comoAdaptar;
}

/// País escolhido na etapa 1 + títulos reais que estão estourando lá (etapa 2).
class MercadoAlvo {
  MercadoAlvo({required this.mercado, required this.regiao, required this.idioma, required this.termoBusca});
  final String mercado;
  final String regiao; // código do país (BR, US, MX…)
  final String idioma; // código do idioma (pt, en, es…)
  final String termoBusca; // termo do nicho no idioma local
  List<Video> titulosReais = [];
  List<String> titulosReaisPt = []; // os mesmos títulos traduzidos
  String? avisoBusca; // por que não tem dados reais (sem chave, cota…)
}

class AdaptacaoIA {
  AdaptacaoIA({
    required this.mercado,
    required this.idioma,
    required this.tituloPt,
    required this.tituloLocal,
    required this.historiaLocal,
    required this.referencias,
    required this.baseadoEm,
    required this.porque,
    this.dados,
  });
  final String mercado;
  final String idioma;
  final String tituloPt;
  final String tituloLocal;
  final String historiaLocal; // o que muda NA HISTÓRIA (não só nas palavras)
  final List<String> referencias;
  final String baseadoEm; // título real do país usado como base
  final String porque;
  final MercadoAlvo? dados;
}

/// Canal concorrente que serve de inspiração (canal sem vídeos).
class ConcorrenteIA {
  ConcorrenteIA({required this.nome, required this.motivo, required this.oQueCopiar, this.canal});
  final String nome;
  final String motivo;
  final String oQueCopiar;
  final Canal? canal; // dados do YouTube, quando o nome bate
}

class ResultadoIA {
  ResultadoIA({
    required this.resumo,
    required this.publico,
    required this.padroes,
    required this.anatomia,
    required this.ideias,
    required this.dobras,
    required this.adaptacoes,
    required this.evitar,
    this.candidatas = 0,
    this.modelo = '',
    this.nicho = '',
    this.termos = const [],
    this.concorrentes = const [],
    this.referencias = const [],
  });

  // Só para canais SEM vídeos (a análise vem dos concorrentes do nicho):
  final String nicho;
  final List<String> termos; // buscas feitas no YouTube
  final List<ConcorrenteIA> concorrentes;
  final List<Video> referencias; // vídeos dos concorrentes que mais estouraram
  bool get canalNovo => nicho.isNotEmpty;

  final String resumo;
  final String publico;
  final List<PadraoIA> padroes;
  final List<AnatomiaIA> anatomia;
  final List<IdeiaIA> ideias;
  final List<DobraIA> dobras;
  final List<AdaptacaoIA> adaptacoes;
  final List<String> evitar;
  final int candidatas; // quantas ideias a IA escreveu antes de escolher
  final String modelo;
}

// ---------------------------------------------------------------------------
// Leitura do JSON
// ---------------------------------------------------------------------------

String _s(dynamic x) => (x ?? '').toString().trim();
List<Map<String, dynamic>> _l(Map<String, dynamic> j, String k) =>
    [for (final x in (j[k] as List?) ?? const []) if (x is Map) Map<String, dynamic>.from(x)];
List<String> _ls(dynamic x) => [for (final e in (x as List?) ?? const []) if (_s(e).isNotEmpty) _s(e)];

/// Resultado da etapa 1.
class EstudoIA {
  EstudoIA({
    required this.resumo,
    required this.publico,
    required this.padroes,
    required this.anatomia,
    required this.candidatas,
    required this.dobras,
    required this.mercados,
    required this.evitar,
  });
  final String resumo;
  final String publico;
  final List<PadraoIA> padroes;
  final List<AnatomiaIA> anatomia;
  final List<IdeiaIA> candidatas;
  final List<DobraIA> dobras;
  final List<MercadoAlvo> mercados;
  final List<String> evitar;

  factory EstudoIA.fromJson(Map<String, dynamic> j) => EstudoIA(
        resumo: _s(j['resumo']),
        publico: _s(j['publico']),
        padroes: [
          for (final p in _l(j, 'padroes'))
            PadraoIA(nome: _s(p['nome']), evidencia: _s(p['evidencia']), porque: _s(p['porque']))
        ],
        anatomia: [
          for (final a in _l(j, 'anatomia'))
            AnatomiaIA(
              titulo: _s(a['titulo']),
              gatilho: _s(a['gatilho']),
              conflito: _s(a['conflito']),
              lacuna: _s(a['lacuna']),
              palavrasFortes: _ls(a['palavrasFortes']),
              porqueFunciona: _s(a['porqueFunciona']),
            )
        ],
        candidatas: [
          for (final i in _l(j, 'candidatas'))
            if (_s(i['titulo']).isNotEmpty)
              IdeiaIA(titulo: _s(i['titulo']), angulo: _s(i['angulo']), baseadoEm: _s(i['baseadoEm']))
        ],
        dobras: [
          for (final d in _l(j, 'dobras'))
            if (_s(d['titulo']).isNotEmpty)
              DobraIA(nicho: _s(d['nicho']), titulo: _s(d['titulo']), comoAdaptar: _s(d['comoAdaptar']))
        ],
        mercados: [
          for (final m in _l(j, 'mercados'))
            if (_s(m['mercado']).isNotEmpty)
              MercadoAlvo(
                mercado: _s(m['mercado']),
                regiao: _s(m['regiao']).toUpperCase(),
                idioma: _s(m['idioma']).toLowerCase(),
                termoBusca: _s(m['termoBusca']),
              )
        ].take(3).toList(),
        evitar: _ls(j['evitar']),
      );
}

/// Resultado da etapa 3.
({List<IdeiaIA> ideias, List<AdaptacaoIA> adaptacoes}) lerSelecao(
    Map<String, dynamic> j, List<MercadoAlvo> mercados) {
  MercadoAlvo? achar(String nome) {
    final n = nome.toLowerCase();
    for (final m in mercados) {
      final x = m.mercado.toLowerCase();
      if (x == n || x.contains(n) || n.contains(x)) return m;
    }
    return null;
  }

  final ideias = [
    for (final i in _l(j, 'ideias'))
      if (_s(i['titulo']).isNotEmpty)
        IdeiaIA(
          titulo: _s(i['titulo']),
          angulo: _s(i['angulo']),
          baseadoEm: _s(i['baseadoEm']),
          nota: (i['nota'] is num ? (i['nota'] as num).round() : int.tryParse(_s(i['nota'])) ?? 0).clamp(0, 10),
          porqueBoa: _s(i['porqueBoa']),
        )
  ]..sort((a, b) => b.nota.compareTo(a.nota));

  return (
    ideias: ideias.take(10).toList(),
    adaptacoes: [
      for (final a in _l(j, 'adaptacoes'))
        if (_s(a['tituloPt']).isNotEmpty)
          AdaptacaoIA(
            mercado: _s(a['mercado']),
            idioma: _s(a['idioma']),
            tituloPt: _s(a['tituloPt']),
            tituloLocal: _s(a['tituloLocal']),
            historiaLocal: _s(a['historiaLocal']),
            referencias: _ls(a['referencias']),
            baseadoEm: _s(a['baseadoEm']),
            porque: _s(a['porque']),
            dados: achar(_s(a['mercado'])),
          )
    ],
  );
}

// ---------------------------------------------------------------------------
// Esquemas (o Gemini garante que a resposta segue esse formato)
// ---------------------------------------------------------------------------

Map<String, dynamic> _str() => {'type': 'STRING'};
Map<String, dynamic> _int() => {'type': 'INTEGER'};
Map<String, dynamic> _arr(Map<String, dynamic> itens) => {'type': 'ARRAY', 'items': itens};
Map<String, dynamic> _obj(Map<String, Map<String, dynamic>> props) => {
      'type': 'OBJECT',
      'properties': props,
      'required': props.keys.toList(),
    };

final esquemaEstudo = _obj({
  'resumo': _str(),
  'publico': _str(),
  'padroes': _arr(_obj({'nome': _str(), 'evidencia': _str(), 'porque': _str()})),
  'anatomia': _arr(_obj({
    'titulo': _str(),
    'gatilho': _str(),
    'conflito': _str(),
    'lacuna': _str(),
    'palavrasFortes': _arr(_str()),
    'porqueFunciona': _str(),
  })),
  'candidatas': _arr(_obj({'titulo': _str(), 'angulo': _str(), 'baseadoEm': _str()})),
  'dobras': _arr(_obj({'nicho': _str(), 'titulo': _str(), 'comoAdaptar': _str()})),
  'mercados': _arr(_obj({'mercado': _str(), 'regiao': _str(), 'idioma': _str(), 'termoBusca': _str()})),
  'evitar': _arr(_str()),
});

final esquemaSelecao = _obj({
  'ideias': _arr(_obj({
    'titulo': _str(),
    'angulo': _str(),
    'baseadoEm': _str(),
    'nota': _int(),
    'porqueBoa': _str(),
  })),
  'adaptacoes': _arr(_obj({
    'mercado': _str(),
    'idioma': _str(),
    'tituloPt': _str(),
    'tituloLocal': _str(),
    'historiaLocal': _str(),
    'referencias': _arr(_str()),
    'baseadoEm': _str(),
    'porque': _str(),
  })),
});

// ---------------------------------------------------------------------------
// Gabarito: o que é ideia boa e o que é ideia genérica.
// Montado a partir das ideias geradas para um canal real de drama familiar
// ("Secretos del Corazón"), avaliadas uma a uma.
// ---------------------------------------------------------------------------

const gabaritoIdeias = '''
GABARITO DE QUALIDADE (use para dar nota de 0 a 10 a cada ideia):

Uma ideia BOA tem:
1. Revelação CONCRETA: um objeto, uma frase ou uma pessoa que o espectador consegue imaginar
   (a campainha, a fechadura trocada, o testamento, a aliança). Nada de "a verdade", "o segredo", "tudo".
2. Situação NOVA: não é um título que já estourou com uma palavra trocada.
   Trocar "aniversário" por "bodas de ouro" ou "festa de noivado" NÃO é ideia nova.
3. LACUNA aberta: o título faz a pergunta e não entrega o final. "...e foi abandonado diante de todos" entrega o final.
4. Respeita os DADOS do canal: usa elementos que performam e evita os que ficam abaixo da mediana
   (se "milionário" fica em 0.6x, não pode ser o centro da ideia).
5. O mesmo TAMANHO, tom e estrutura dos outliers (falas entre aspas, CAIXA ALTA na palavra de choque, reticências).

Proibido (nota máxima 3): "a verdade veio à tona", "o segredo que guardou por X anos" sem dizer qual pista,
"chocou a todos", "o que aconteceu depois", "herdeiro secreto", "império", "karma", "ninguém esperava",
ou qualquer título que só troca a festa/data/lugar de um outlier.

EXEMPLOS AVALIADOS (canal de drama de casamento e traição):
- 9/10 "No meio da festa de noivado, a campainha tocou e a verdadeira esposa entrou"
  → revelação concreta (a verdadeira esposa), cena visual, curto, deixa a pergunta: e agora?
- 9/10 "'Voltei para recuperar o que é meu', disse o ex-marido falido; Mas ela já tinha trocado a fechadura e o nome"
  → fala entre aspas como os outliers, virada com detalhe físico (fechadura, nome), justiça sem entregar tudo.
- 8/10 "Estava prestes a assinar os papéis do divórcio... até que o advogado revelou o testamento secreto"
  → objeto concreto (testamento) e uma terceira pessoa que muda o jogo; mesma estrutura "estava prestes a... até que".
- 5/10 "No nosso aniversário de casamento, meu marido atendeu o celular e chamou a amante de 'esposa'"
  → o deslize é bom, mas é o outlier do aniversário com outra cena: derivado demais.
- 4/10 "Ele a expulsou de casa com apenas uma mala... mas o império que ela construiu o destruiu meses depois"
  → "império" é vago e a vingança-sucesso é clichê.
- 3/10 "'Você nunca será aceita na minha família', disse a sogra; Naquela mesma noite, a verdade veio à tona"
  → "a verdade veio à tona" não diz nada.
- 3/10 "No jantar de bodas de ouro, a esposa revelou o segredo que guardou por 50 anos"
  → segredo sem nenhuma pista concreta e é só o outlier do aniversário com outra data.
- 2/10 "'Você é pobre demais para sentar à minha mesa', disse o irmão; O herdeiro secreto apareceu depois"
  → clichê (herdeiro secreto).
- 2/10 "O bilionário fingiu ser um mendigo para testar a noiva..."
  → o tema milionário/bilionário fica ABAIXO da mediana neste canal: ignora os dados.
''';

const gabaritoAdaptacao = '''
GABARITO DE ADAPTAÇÃO DE MERCADO:
- RUIM (nota 2): o mesmo título com a festa trocada. "No churrasco de domingo, minha esposa pegou o microfone e disse:
  'Quero brindar ao meu amante!'" e "Na festa de Ação de Graças, meu marido levantou o copo..." são o MESMO título.
- BOM: a HISTÓRIA muda para um conflito que só existe (ou pesa muito mais) naquele país e que aparece nos títulos
  reais que estão estourando lá. Ex.: no Brasil, briga por herança no inventário da casa da mãe, sogra que mora
  junto, pensão, chá revelação, igreja; nos EUA, acordo pré-nupcial, fundo de herança (trust), HOA, custódia;
  no México, a hacienda da família, padrinhos, quinceañera, novela.
- Use a ESTRUTURA dos títulos reais daquele país (tamanho, CAIXA ALTA, aspas, emojis ou não), não a do canal original.
- "historiaLocal" explica o que mudou NA HISTÓRIA, não nas palavras.
- "baseadoEm" cita um título real do país (da lista) que inspirou a adaptação.
''';

// ---------------------------------------------------------------------------
// Prompts
// ---------------------------------------------------------------------------

String _duracao(int s) => s <= 0 ? '?' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
String _data(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Número curto (12.3 mil, 1.2 mi) sem depender da interface.
String compactoTexto(int n) {
  if (n >= 1000000000) return '${(n / 1e9).toStringAsFixed(1)} bi';
  if (n >= 1000000) return '${(n / 1e6).toStringAsFixed(1)} mi';
  if (n >= 1000) return '${(n / 1e3).toStringAsFixed(1)} mil';
  return '$n';
}

String _dadosCanal(AnaliseCanal a, {int maxVideos = 60}) {
  final c = a.canal;
  final videos = [...a.videos]..sort((x, y) => y.views.compareTo(x.views));
  final outliers = a.outliers.toSet();
  final linhas = [
    for (final v in videos.take(maxVideos))
      '- ${outliers.contains(v) ? '[OUTLIER] ' : ''}${compactoTexto(v.views)} views '
          '(${a.vezesMediana(v).toStringAsFixed(1)}x a mediana) · ${_duracao(v.duracaoSegundos)} · ${_data(v.publicadoEm)}\n'
          '  "${v.titulo}"${v.foiTraduzido ? '\n  original: "${v.tituloOriginal}"' : ''}',
  ];
  final idioma = a.idiomaOriginal.isEmpty ? 'desconhecido' : nomeIdioma(a.idiomaOriginal);
  final temas = [
    for (final t in a.temasFortes.take(8)) '${t.nome} (${t.vezesMediana.toStringAsFixed(1)}x, ${t.videos.length} vídeos)'
  ];
  final fracos = [for (final t in a.temasFracos) '${t.nome} (${t.vezesMediana.toStringAsFixed(1)}x)'];
  return '''
CANAL: ${c.nome}
País: ${c.pais.isEmpty ? 'não informado' : c.pais} · idioma original dos títulos: $idioma (${a.idiomaOriginal})
Inscritos: ${compactoTexto(c.inscritos)} · vídeos analisados: ${a.videos.length} · mediana de views: ${compactoTexto(a.medianaViews)}
Tipo detectado pelas regras do app: ${a.narrativo ? 'histórias narradas (títulos são cenas)' : 'canal de temas/assuntos'}
Palavras que se repetem e performam: ${temas.isEmpty ? 'nenhuma' : temas.join('; ')}
Palavras que ficam ABAIXO da mediana (evitar como centro): ${fracos.isEmpty ? 'nenhuma' : fracos.join('; ')}

VÍDEOS (do mais visto ao menos visto; títulos traduzidos para português; [OUTLIER] = 2x+ a mediana):
${linhas.join('\n')}''';
}

/// Etapa 1: estudo do canal + 25 ideias candidatas + escolha dos mercados.
String montarPromptEstudo(AnaliseCanal a, {String foco = ''}) => '''
Você é um estrategista de canais "dark" do YouTube (canais sem rosto, com narração e imagens).
Estude o canal abaixo usando SÓ os dados reais dele. Responda em português do Brasil.

${_dadosCanal(a)}
${foco.trim().isEmpty ? '' : '\nPEDIDO DO USUÁRIO (priorize isto): ${foco.trim()}\n'}
$gabaritoIdeias

O QUE DEVOLVER:
- "resumo": 2 a 3 frases: o que é o canal e o motivo principal de os outliers estourarem.
- "publico": quem assiste e qual desejo/emoção o canal entrega.
- "padroes": 4 a 6 padrões que separam os outliers dos vídeos fracos. "evidencia" com números e títulos
  do canal; "porque" explica a psicologia. Compare com os vídeos fracos.
- "anatomia": para cada um dos 5 maiores outliers, desmonte o título:
  "gatilho" (o que faz parar de rolar a tela), "conflito" (quem contra quem, e o que está em jogo),
  "lacuna" (a pergunta que fica sem resposta e obriga o clique), "palavrasFortes" (as palavras de choque
  exatamente como aparecem) e "porqueFunciona" (1 frase ligando ao público).
- "candidatas": 25 títulos NOVOS e DIFERENTES entre si para o mesmo canal, seguindo o gabarito.
  Varie o tipo de revelação (objeto, frase, pessoa, documento, lugar), quem conta a história e o cenário.
  "angulo" diz o que é novo; "baseadoEm" cita o outlier ou padrão de origem.
- "dobras": 6 títulos levando a ESTRUTURA do gancho vencedor para 6 nichos dark diferentes deste
  (ex.: true crime, mistérios, história antiga, terror, sobrevivência, biografias), escolhendo nichos onde
  a estrutura faz sentido. "comoAdaptar" diz o que foi trocado e o que foi mantido.
- "mercados": 3 países DIFERENTES do mercado original${a.idiomaOriginal == 'pt' ? '' : ' (um deles deve ser o Brasil)'}
  onde esse tipo de história tem público grande. "regiao" é o código do país (ex.: BR, US, MX),
  "idioma" o código do idioma (ex.: pt, en, es) e "termoBusca" um termo CURTO (2 a 4 palavras), no idioma
  local, que alguém digitaria no YouTube daquele país para achar esse tipo de vídeo.
- "evitar": 3 coisas que os dados mostram que não funcionam neste canal (cite números).
''';

/// Etapa 3: escolher as 10 melhores ideias e adaptar o gancho para cada país.
String montarPromptSelecao(AnaliseCanal a, EstudoIA e, {String foco = ''}) =>
    montarPromptSelecaoCom(_dadosCanal(a, maxVideos: 30), e, foco: foco);

/// Igual à etapa 3, mas com o contexto já pronto (canal com vídeos ou nicho de um canal novo).
String montarPromptSelecaoCom(String contexto, EstudoIA e, {String foco = ''}) {
  final candidatas = [
    for (var i = 0; i < e.candidatas.length; i++)
      '${i + 1}. "${e.candidatas[i].titulo}" (ângulo: ${e.candidatas[i].angulo}; base: ${e.candidatas[i].baseadoEm})'
  ];
  final anatomia = [
    for (final x in e.anatomia)
      '- "${x.titulo}": gatilho=${x.gatilho}; conflito=${x.conflito}; lacuna=${x.lacuna}'
  ];
  final mercados = <String>[];
  for (final m in e.mercados) {
    final b = StringBuffer('\n### ${m.mercado} (região ${m.regiao}, idioma ${m.idioma}, busca: "${m.termoBusca}")\n');
    if (m.titulosReais.isEmpty) {
      b.write('Sem títulos reais (${m.avisoBusca ?? 'busca indisponível'}). Use seu conhecimento do país, '
          'mas avise em "baseadoEm" que não houve dados reais.\n');
    } else {
      b.write('Títulos que mais estouraram nos últimos 12 meses (views ÷ inscritos do canal que postou):\n');
      for (var i = 0; i < m.titulosReais.length; i++) {
        final v = m.titulosReais[i];
        final pt = i < m.titulosReaisPt.length ? m.titulosReaisPt[i] : '';
        b.write('- ${compactoTexto(v.views)} views (${v.multiplicador.toStringAsFixed(1)}x os inscritos): '
            '"${v.titulo}"${pt.isNotEmpty && pt != v.titulo ? ' → em português: "$pt"' : ''}\n');
      }
    }
    mercados.add(b.toString());
  }

  return '''
Você é um editor exigente de títulos de canais "dark" do YouTube. Responda em português do Brasil.

$contexto

ANATOMIA DOS GANCHOS QUE ESTOURARAM:
${anatomia.join('\n')}
${foco.trim().isEmpty ? '' : '\nPEDIDO DO USUÁRIO (priorize isto): ${foco.trim()}\n'}
$gabaritoIdeias

IDEIAS CANDIDATAS (escritas por outro roteirista):
${candidatas.join('\n')}

TAREFA 1 — "ideias": avalie TODAS as candidatas com o gabarito e devolva as 10 melhores, da melhor para a pior.
- Você PODE reescrever uma candidata para deixá-la mais concreta (trocar "o segredo" pela pista real,
  cortar o final entregue). Se reescrever, a nota é da versão reescrita.
- Não devolva duas ideias com a mesma revelação ou o mesmo cenário.
- "nota" de 0 a 10, sendo honesto: se nenhuma passa de 6, dê 6. "porqueBoa" em 1 frase cita o critério do gabarito.
- "baseadoEm" cita o outlier ou padrão do canal.

TAREFA 2 — "adaptacoes": para cada país abaixo, crie 1 adaptação do gancho mais forte do canal.
$gabaritoAdaptacao
${mercados.join()}
- "mercado" com o mesmo nome usado acima; "idioma" é o código; "tituloLocal" no idioma do país, com a
  estrutura dos títulos reais de lá; "tituloPt" é a tradução; "referencias" são 2 a 4 elementos culturais
  reais usados na história.
''';
}

// ---------------------------------------------------------------------------
// Etapa 2: títulos reais de cada país
// ---------------------------------------------------------------------------

/// Busca no YouTube os títulos que estão estourando no nicho em cada país.
/// Sem chave do YouTube (modo demo), os mercados ficam sem dados reais.
Future<void> buscarMercados(
  List<MercadoAlvo> mercados,
  YouTubeService? youtube, {
  Tradutor? tradutor,
  void Function(String)? aviso,
  String etapa = 'Etapa 2 de 3',
}) async {
  for (final m in mercados) {
    if (youtube == null) {
      m.avisoBusca = 'modo demo, sem chave do YouTube';
      continue;
    }
    if (m.termoBusca.isEmpty) {
      m.avisoBusca = 'a IA não sugeriu termo de busca';
      continue;
    }
    aviso?.call('$etapa: buscando os títulos que estouram em ${m.mercado} ("${m.termoBusca}")…');
    try {
      final r = await youtube.buscar(
        termo: m.termoBusca,
        dias: 365,
        idioma: m.idioma.isEmpty ? null : m.idioma,
        regiao: RegExp(r'^[A-Z]{2}$').hasMatch(m.regiao) ? m.regiao : null,
        maxResultados: 25,
      );
      m.titulosReais = melhoresTitulos(r.videos);
      if (m.titulosReais.isEmpty) m.avisoBusca = 'a busca não achou vídeos';
    } catch (e) {
      m.avisoBusca = 'a busca falhou: $e';
      continue;
    }
    if (m.titulosReais.isNotEmpty && m.idioma != 'pt') {
      try {
        final t = await (tradutor ?? Tradutor()).traduzir([for (final v in m.titulosReais) v.titulo]);
        m.titulosReaisPt = t.textos;
      } catch (_) {
        // Sem tradução: a IA lê o original.
      }
    }
  }
}

/// Os vídeos que mais superaram o tamanho do próprio canal (sinal de que o TÍTULO puxou views).
List<Video> melhoresTitulos(List<Video> videos, {int max = 10}) {
  final bons = videos.where((v) => v.views >= 10000).toList()
    ..sort((a, b) => b.multiplicador.compareTo(a.multiplicador));
  return bons.take(max).toList();
}

// ---------------------------------------------------------------------------
// As 3 etapas juntas
// ---------------------------------------------------------------------------

/// Etapas 2 e 3: busca os títulos reais de cada país e escolhe as 10 melhores ideias.
Future<({List<IdeiaIA> ideias, List<AdaptacaoIA> adaptacoes})> selecionarEAdaptar(
  Gemini ia,
  EstudoIA estudo,
  String contexto, {
  String foco = '',
  YouTubeService? youtube,
  Tradutor? tradutor,
  void Function(String)? aviso,
  String etapa2 = 'Etapa 2 de 3',
  String etapa3 = 'Etapa 3 de 3',
}) async {
  await buscarMercados(estudo.mercados, youtube, tradutor: tradutor, aviso: aviso, etapa: etapa2);

  aviso?.call('$etapa3: a IA está avaliando as ${estudo.candidatas.length} ideias e adaptando para cada país…');
  try {
    return lerSelecao(
      await ia.gerarJson(montarPromptSelecaoCom(contexto, estudo, foco: foco), esquemaSelecao,
          temperatura: 0.6, aviso: aviso),
      estudo.mercados,
    );
  } on ErroIA {
    // Se esta etapa falhar (ex.: limite), mostra as candidatas sem nota.
    return (ideias: estudo.candidatas.take(10).toList(), adaptacoes: <AdaptacaoIA>[]);
  }
}

Future<ResultadoIA> analisarComIA(
  Gemini ia,
  AnaliseCanal analise, {
  String foco = '',
  YouTubeService? youtube,
  Tradutor? tradutor,
  void Function(String)? aviso,
}) async {
  aviso?.call('Etapa 1 de 3: a IA está estudando o canal e escrevendo 25 ideias…');
  final estudo = EstudoIA.fromJson(await ia.gerarJson(
    montarPromptEstudo(analise, foco: foco),
    esquemaEstudo,
    aviso: aviso,
  ));
  if (estudo.candidatas.isEmpty && estudo.padroes.isEmpty) {
    throw ErroIA('A IA devolveu uma resposta vazia. Clique em "Gerar de novo".');
  }

  final sel = await selecionarEAdaptar(ia, estudo, _dadosCanal(analise, maxVideos: 30),
      foco: foco, youtube: youtube, tradutor: tradutor, aviso: aviso);

  return ResultadoIA(
    resumo: estudo.resumo,
    publico: estudo.publico,
    padroes: estudo.padroes,
    anatomia: estudo.anatomia,
    ideias: sel.ideias,
    dobras: estudo.dobras,
    adaptacoes: sel.adaptacoes,
    evitar: estudo.evitar,
    candidatas: estudo.candidatas.length,
    modelo: await ia.modelo(),
  );
}
