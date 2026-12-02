import 'dart:math';

import '../models.dart';

// ============================================================================
// 1) Entender o que o usuário colou (link, @handle ou ID)
// ============================================================================

class ReferenciaCanal {
  const ReferenciaCanal({this.id, this.handle, this.busca});
  final String? id; // UCxxxxxxxxxxxxxxxxxxxxxx
  final String? handle; // @nome
  final String? busca; // nome solto ou link antigo (/c/ ou /user/)
  bool get vazio => id == null && handle == null && busca == null;
}

ReferenciaCanal interpretarEntradaCanal(String entrada) {
  var t = entrada.trim();
  if (t.isEmpty) return const ReferenciaCanal();

  final idRegex = RegExp(r'^UC[\w-]{22}$');
  if (idRegex.hasMatch(t)) return ReferenciaCanal(id: t);
  if (t.startsWith('@')) return ReferenciaCanal(handle: t);

  if (t.contains('youtube.com') || t.contains('youtu.be')) {
    if (!t.startsWith('http')) t = 'https://$t';
    final segs = Uri.tryParse(t)?.pathSegments.where((s) => s.isNotEmpty).toList() ?? [];
    for (var i = 0; i < segs.length; i++) {
      final s = Uri.decodeComponent(segs[i]);
      if (s.startsWith('@')) return ReferenciaCanal(handle: s);
      if (s == 'channel' && i + 1 < segs.length) return ReferenciaCanal(id: segs[i + 1]);
      if ((s == 'c' || s == 'user') && i + 1 < segs.length) {
        return ReferenciaCanal(busca: Uri.decodeComponent(segs[i + 1]));
      }
    }
    return const ReferenciaCanal();
  }
  return ReferenciaCanal(busca: t);
}

/// "PT1H2M3S" -> 3723 segundos.
int duracaoIso(String? iso) {
  if (iso == null) return 0;
  final m = RegExp(r'PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?').firstMatch(iso);
  if (m == null) return 0;
  int g(int i) => int.tryParse(m.group(i) ?? '') ?? 0;
  return g(1) * 3600 + g(2) * 60 + g(3);
}

// ============================================================================
// 2) Resultado da análise
// ============================================================================

class Insight {
  Insight(this.titulo, this.outliers, this.resto, this.conclusao);
  final String titulo;
  final String outliers; // valor nos vídeos que estouraram
  final String resto; // valor nos demais
  final String conclusao;
}

/// Um assunto (canal de tema) ou elemento da história (canal narrativo)
/// que se repete nos títulos, com o desempenho dele.
class Tema {
  Tema({required this.nome, required this.chave, required this.videos, required this.vezesMediana, required this.proprio});
  final String nome; // como aparece: "Tutancâmon", "duque", "surpresa inesperada"
  final String chave; // minúsculo, para comparar
  final List<Video> videos;
  final double vezesMediana; // mediana de (views ÷ mediana do canal) dos vídeos com o tema
  final bool proprio; // nome próprio (pessoa, lugar, caso)
}

/// Um título que estourou.
/// Canal de tema: [modelo] tem o assunto trocado por [TEMA].
/// Canal narrativo: [modelo] é o próprio gancho, e [estrutura] diz como ele foi montado.
class Formato {
  Formato({
    required this.modelo,
    required this.origem,
    required this.vezesMediana,
    this.temaOriginal,
    this.estrutura = const [],
  });
  final String modelo;
  final Video origem;
  final double vezesMediana;
  final Tema? temaOriginal;
  final List<String> estrutura;
}

class Ideia {
  Ideia({required this.titulo, required this.motivo});
  final String titulo;
  final String motivo; // de onde veio a ideia
}

class Dobra {
  Dobra({required this.nicho, required this.formato, required this.titulo, this.trocas = const []});
  final String nicho;
  final Formato formato;
  final String titulo;
  final List<String> trocas; // ex.: "duque → CEO"
}

class Adaptacao {
  Adaptacao({required this.mercado, required this.idioma, required this.referencias, required this.titulos});
  final String mercado;
  final String idioma;
  final List<String> referencias; // referências locais ou trocas de cenário
  final List<String> titulos;
}

class AnaliseCanal {
  AnaliseCanal({
    required this.canal,
    required this.videos,
    required this.outliers,
    required this.medianaViews,
    required this.idiomaOriginal,
    required this.narrativo,
    required this.temasFortes,
    required this.temasFracos,
    required this.dna,
    required this.formatos,
    required this.ideias,
    required this.dobras,
    required this.adaptacoes,
  });

  final Canal canal;
  final List<Video> videos;
  final List<Video> outliers;
  final int medianaViews;
  final String idiomaOriginal;

  /// true = canal de histórias narradas (títulos são cenas com reviravolta);
  /// false = canal de temas ("A verdade sobre X").
  final bool narrativo;
  final List<Tema> temasFortes;
  final List<Tema> temasFracos;
  final List<Insight> dna;
  final List<Formato> formatos;
  final List<Ideia> ideias;
  final List<Dobra> dobras;
  final List<Adaptacao> adaptacoes;

  /// Quantas vezes um vídeo superou a mediana do próprio canal.
  double vezesMediana(Video v) => v.views / max(1, medianaViews);
}

// ============================================================================
// 3) Ferramentas de texto
// ============================================================================

const _stopwords = {
  // português: artigos, preposições, pronomes, verbos comuns
  'a', 'o', 'as', 'os', 'um', 'uma', 'uns', 'umas', 'de', 'do', 'da', 'dos', 'das', 'em', 'no', 'na',
  'nos', 'nas', 'ao', 'aos', 'à', 'às', 'num', 'numa', 'pelo', 'pela', 'pelos', 'pelas', 'por',
  'para', 'pra', 'com', 'sem', 'contra', 'entre', 'após', 'durante', 'sob', 'sobre', 'até', 'que',
  'quem', 'qual', 'como', 'porque', 'e', 'ou', 'mas', 'nem', 'se', 'seu', 'sua', 'seus', 'suas', 'meu',
  'minha', 'meus', 'minhas', 'nosso', 'nossa', 'ele', 'ela', 'eles', 'elas', 'dele', 'dela', 'deles',
  'delas', 'eu', 'você', 'vocês', 'me', 'te', 'lhe', 'lhes', 'mim', 'isso', 'isto', 'esse', 'essa',
  'este', 'esta', 'aquele', 'aquela', 'foi', 'foram', 'era', 'ser', 'sou', 'está', 'estava', 'há', 'tem',
  'ter', 'tinha', 'fez', 'disse', 'quer', 'vai', 'são', 'mais', 'muito', 'tão', 'tanto', 'nunca',
  'ninguém', 'alguém', 'algo', 'nada', 'tudo', 'todo', 'toda', 'todos', 'todas', 'cada', 'outro', 'outra',
  'mesmo', 'mesma', 'aqui', 'quando', 'onde', 'assim', 'então', 'agora', 'sempre', 'apenas', 'bem',
  'mal', 'sequer', 'não', 'sim', 'já', 'ainda', 'depois', 'antes', 'parte', 'vídeo', 'video', 'canal',
  'shorts', 'ep', 'episódio', 'história', 'historia', 'histórias', 'nome', 'frente', 'mão', 'mãos',
  'hora', 'horas', 'primeiro', 'primeira', 'último', 'última',
  // palavras de "formato" (não são tema): ficam no título, mas não viram assunto
  'ano', 'anos', 'dia', 'dias', 'vez', 'vezes', 'durma', 'dormir', 'ouvindo', 'ouça', 'explica',
  'explicado', 'explicados', 'verdade', 'segredo', 'segredos', 'coisas', 'conta', 'contou', 'contaram',
  'cientistas', 'completa', 'completo', 'real', 'reais', 'temem', 'escondia', 'escondiam',
  'mistério', 'mistérios', 'caso', 'casos', 'lado', 'sombrio', 'sombria', 'medo', 'têm', 'pode',
  'aconteceu', 'acontece', 'descobriram', 'encontraram', 'descobrir', 'decidiu', 'assustador',
  'assustadora', 'estranho', 'estranha', 'incrível', 'terrível', 'perturbador', 'chocante', 'grande',
  'maior', 'melhor', 'pior', 'velho', 'velha', 'novo', 'nova', 'esperava', 'realmente', 'demais',
  'sabia', 'queria', 'podia', 'dizia', 'fazia', 'sentia', 'vivia', 'havia',
  // inglês
  'the', 'an', 'of', 'to', 'in', 'on', 'for', 'and', 'or', 'is', 'are', 'was', 'were', 'with', 'this',
  'that', 'what', 'who', 'why', 'how', 'you', 'your', 'from', 'at', 'by', 'it', 'its', 'be',
  'nobody', 'never', 'about', 'into', 'story', 'stories', 'part', 'full',
  // espanhol
  'el', 'la', 'los', 'las', 'del', 'al', 'en', 'con', 'una', 'uno', 'su', 'sus', 'es', 'lo', 'qué',
  'nadie', 'y',
};

/// Terminações típicas de verbo ("perguntou", "riram", "olhava", "fazendo", "estendeu",
/// "casar") e de particípio ("obrigada", "perdido").
final _verbo = RegExp(
    r'(ou|aram|eram|iram|avam|ava|iam|ndo|ei|iu|eu|amos|emos|imos|asse|esse|isse|ada|ado|ida|ido|[^\s]{3}(ar|er|ir))$');

/// Particípio/adjetivo ("inesperada", "perdida"): não vira tema sozinho,
/// mas pode completar um par ("surpresa inesperada", "herdeira perdida").
final _participio = RegExp(r'(ada|ado|ida|ido)$');

/// Palavras que parecem verbo pela terminação, mas são substantivos.
const _naoSaoVerbos = {
  'rei', 'lei', 'mundo', 'segundo', 'fundo', 'ouro', 'tesouro', 'museu', 'plebeu', 'chapéu', 'céu',
  'europeu', 'troféu', 'véu', 'réu', 'judeu', 'criada', 'espada', 'estrada', 'fada', 'madrugada',
  'namorada', 'namorado', 'soldado', 'cunhado', 'cunhada', 'mercado', 'passado', 'reinado', 'ducado',
  'condado', 'marido', 'vestido', 'partido', 'sentido', 'altar', 'lugar', 'mulher', 'colher', 'prazer',
  'poder', 'jantar', 'olhar', 'luar', 'militar', 'familiar', 'pomar', 'colar', 'solar', 'talher',
  'senhor', 'amor', 'ódio',
};

/// Palavras que podem ligar partes de um nome próprio ("Vale dos Reis").
const _conectores = {'de', 'do', 'da', 'dos', 'das', 'of', 'the', 'del'};

final _letraMaiuscula = RegExp(r'^\p{Lu}', unicode: true);
final _pontaNaoLetra = RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true);
final _terminaPontuacao = RegExp(r'[^\p{L}\p{N}]$', unicode: true);
final _terminaFrase = RegExp(r'''[.!?:…"“”«»—–-]$''');
final _comecaPontuacao = RegExp(r'^[^\p{L}\p{N}]', unicode: true);
final _romano = RegExp(r'^[IVXLC]+$');

/// Verbos comuns em 1ª pessoa/presente que a regra de terminação não pega ("quero", "tenho").
const _verbosComuns = {
  'quero', 'queria', 'tenho', 'tinha', 'estou', 'vou', 'posso', 'pode', 'preciso', 'sei', 'fiz', 'vi',
  'disse', 'diz', 'faz', 'fez', 'vai', 'vem', 'veio', 'deu', 'dou', 'quer', 'quis', 'pôs', 'põe',
  'want', 'have', 'said', 'says', 'quiero', 'tengo', 'dijo', 'hizo',
};

bool _ehPalavraTema(String w) =>
    w.length >= 4 &&
    !_stopwords.contains(w) &&
    !_verbosComuns.contains(w) &&
    int.tryParse(w) == null &&
    (_naoSaoVerbos.contains(w) || !_verbo.hasMatch(w));

/// Palavras do título em minúsculas, na ordem ('' onde há pontuação).
List<String> _sequencia(String titulo) {
  final saida = <String>[];
  for (final bruto in titulo.split(RegExp(r'\s+'))) {
    final w = bruto.replaceAll(_pontaNaoLetra, '').toLowerCase();
    if (_comecaPontuacao.hasMatch(bruto)) saida.add('');
    saida.add(w);
    if (_terminaPontuacao.hasMatch(bruto)) saida.add('');
  }
  return saida;
}

bool _completaPar(String w) =>
    _ehPalavraTema(w) || (w.length >= 5 && !_stopwords.contains(w) && _participio.hasMatch(w));

/// Palavras soltas e pares de palavras seguidas ("surpresa inesperada").
Set<String> _palavrasEPares(String titulo) {
  final seq = _sequencia(titulo);
  final saida = <String>{};
  for (var i = 0; i < seq.length; i++) {
    final w = seq[i];
    if (!_ehPalavraTema(w)) continue;
    saida.add(w);
    if (i + 1 < seq.length && _completaPar(seq[i + 1])) saida.add('$w ${seq[i + 1]}');
  }
  return saida;
}

/// Nomes próprios no meio da frase: "Ramsés II", "Vale dos Reis", "Passo Dyatlov".
/// Ignora a primeira palavra da frase (maiúscula só pela posição) e palavras
/// GRITADAS em caixa alta (são ênfase, não nome).
List<String> _nomesProprios(String titulo) {
  final saida = <String>[];
  var atual = <String>[];
  void fechar() {
    while (atual.isNotEmpty && _conectores.contains(atual.last.toLowerCase())) {
      atual.removeLast();
    }
    if (atual.isNotEmpty) saida.add(atual.join(' '));
    atual = [];
  }

  var inicioDeFrase = true;
  for (final bruto in titulo.split(RegExp(r'\s+'))) {
    final w = bruto.replaceAll(_pontaNaoLetra, '');
    if (_comecaPontuacao.hasMatch(bruto)) {
      fechar();
      inicioDeFrase = true;
    }
    if (w.isEmpty) {
      fechar();
      continue;
    }
    final minusculo = w.toLowerCase();
    final gritada = w.length >= 2 && w == w.toUpperCase() && !_romano.hasMatch(w);
    final ehNome = _letraMaiuscula.hasMatch(w) && !gritada && !_stopwords.contains(minusculo);
    if (ehNome && !inicioDeFrase) {
      atual.add(w);
    } else if (_romano.hasMatch(w) && atual.isNotEmpty) {
      atual.add(w);
    } else if (_conectores.contains(minusculo) && atual.isNotEmpty) {
      atual.add(w);
    } else {
      fechar();
    }
    inicioDeFrase = _terminaFrase.hasMatch(bruto);
    if (_terminaPontuacao.hasMatch(bruto)) fechar();
  }
  fechar();
  return saida.where((n) => n.length >= 3).toList();
}

double _media(Iterable<num> xs) => xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;

/// Mediana "de baixo": com 2 vídeos fica com o MENOR valor. Assim um único vídeo
/// viral não transforma uma palavra em "127x" só por aparecer em 2 títulos.
double _medianaBaixa(Iterable<double> xs) {
  final l = xs.toList()..sort();
  return l.isEmpty ? 0 : l[(l.length - 1) ~/ 2];
}

double _pct(List<Video> vs, bool Function(Video) f) => vs.isEmpty ? 0 : vs.where(f).length * 100 / vs.length;

/// Deixa maiúscula a primeira LETRA (mesmo que o texto comece com aspas).
String _cap(String s) {
  final m = RegExp(r'\p{L}', unicode: true).firstMatch(s);
  if (m == null) return s;
  return s.substring(0, m.start) + s[m.start].toUpperCase() + s.substring(m.start + 1);
}

String _x(double v) => '${v.toStringAsFixed(1)}x';

/// Troca uma palavra inteira mantendo o jeito que estava escrita (CAIXA ALTA, Maiúscula…).
String _trocarPalavra(String texto, String de, String para) {
  final r = RegExp('(?<!\\p{L})${RegExp.escape(de)}(?!\\p{L})', caseSensitive: false, unicode: true);
  return texto.replaceAllMapped(r, (m) {
    final original = m[0]!;
    if (original.length > 1 && original == original.toUpperCase()) return para.toUpperCase();
    if (_letraMaiuscula.hasMatch(original)) return _cap(para);
    return para;
  });
}

bool _contemPalavra(String texto, String palavra) =>
    RegExp('(?<!\\p{L})${RegExp.escape(palavra)}(?!\\p{L})', caseSensitive: false, unicode: true)
        .hasMatch(texto);

/// Gênero aproximado de um substantivo em português (para não trocar "o duque" por "o princesa").
bool _feminino(String w) {
  final u = w.split(' ').first;
  return RegExp(r'(a|ã|ãe|esa|triz|dade|gem)$').hasMatch(u);
}

// ============================================================================
// 4) Estrutura dos ganchos (serve para os dois tipos de canal)
// ============================================================================

final _estruturas = <String, RegExp>{
  'Reviravolta ("Mas…", "Até que…")': RegExp(r'(\.\.\.|…)\s*(mas|até que|porém|só que)|\bmas\b|\baté que\b'),
  'Fala entre aspas': RegExp(r'''["“”«»]'''),
  'Narrado em 1ª pessoa': RegExp(r'(?<!\p{L})(eu|me|mim|meu|minha|meus|minhas|comigo)(?!\p{L})', unicode: true),
  'Humilhação → virada': RegExp(r'(?<!\p{L})(rir|riram|riu|zomb|humilh|despre|ignor|rejeit|expuls|abandon|tra[ií])', unicode: true),
  'Identidade revelada': RegExp(r'quem (eu|ela|ele) (era|é)|descobr|identidade|verdadeir|herdeir|disfar'),
  'Reticências (suspense)': RegExp(r'(\.\.\.|…)'),
};

List<String> estruturaDoTitulo(String titulo) {
  final t = titulo.toLowerCase();
  return [for (final e in _estruturas.entries) if (e.value.hasMatch(t)) e.key];
}

/// Canal narrativo = títulos longos, em cena, com fala, reticências ou 1ª pessoa.
bool _ehNarrativo(List<Video> videos) {
  if (videos.isEmpty) return false;
  final longos = _media(videos.map((v) => v.titulo.length)) >= 70;
  final cenas = videos.where((v) {
    final e = estruturaDoTitulo(v.titulo);
    return e.contains('Fala entre aspas') ||
        e.contains('Reticências (suspense)') ||
        e.contains('Narrado em 1ª pessoa') ||
        e.contains('Reviravolta ("Mas…", "Até que…")');
  }).length;
  return longos || cenas >= videos.length * 0.5;
}

// ============================================================================
// 5) Listas de referência
// ============================================================================

/// Canal de tema: nichos "dark" para dobrar o formato, com temas de exemplo.
const nichosParaDobra = {
  'Mitologia': ['Medusa', 'Hades', 'o Minotauro'],
  'Lendas urbanas': ['a Loira do Banheiro', 'o Homem do Saco', 'a Dama de Branco'],
  'Desastres': ['Chernobyl', 'o Titanic', 'Pompeia'],
  'Mistérios do oceano': ['a Fossa das Marianas', 'o Triângulo das Bermudas', 'o Bloop'],
  'Espaço': ['o Sinal Wow!', 'Oumuamua', 'a Estrela de Tabby'],
  'Civilizações antigas': ['Göbekli Tepe', 'os Maias', 'a Ilha de Páscoa'],
  'Guerras': ['a Batalha de Stalingrado', 'Hiroshima', 'a Muralha de Adriano'],
  'Psicologia sombria': ['o Experimento de Stanford', 'o Efeito Espectador', 'o Experimento de Milgram'],
  'Lugares abandonados': ['Pripyat', 'Hashima', 'a Cidade Fantasma de Kolmanskop'],
  'Criptídeos': ['o Mothman', 'o Pé-Grande', 'o Chupa-Cabra'],
};

/// Canal de tema: referências culturais reais por mercado (já escritas em português).
const mercados = [
  ('Brasil', 'pt', ['a Mula sem Cabeça', 'o ET de Varginha', 'o Edifício Joelma', 'o Curupira']),
  ('Estados Unidos', 'en', ['a Área 51', 'a Bruxa Bell', 'Roswell', 'o Assassino do Zodíaco']),
  ('México e América Latina', 'es', ['La Llorona', 'o Chupa-Cabra', 'a Ilha das Bonecas', 'o Charro Negro']),
  ('Espanha', 'es', ['a Santa Compaña', 'as Caras de Bélmez', 'o Palácio de Linares', 'o Caso Vallecas']),
  ('Reino Unido', 'en', ['Jack, o Estripador', 'o Monstro do Lago Ness', 'o Poltergeist de Enfield', 'a Torre de Londres']),
];

/// Canal narrativo: personagens e cenários de romance/realeza e o equivalente em outros nichos.
/// Cada troca mantém o gênero (masculino por masculino, feminino por feminino).
const dobrasDePersonagens = <String, Map<String, String>>{
  'Romance moderno (CEO)': {
    'duque': 'CEO', 'duquesa': 'herdeira', 'príncipe': 'bilionário', 'princesa': 'herdeira',
    'rei': 'magnata', 'rainha': 'matriarca', 'cavaleiro': 'segurança', 'plebeu': 'estagiário',
    'plebeia': 'secretária', 'conde': 'empresário', 'condessa': 'socialite', 'lorde': 'milionário',
    'baile': 'festa da empresa', 'castelo': 'mansão', 'criada': 'faxineira', 'servo': 'motorista',
    'camponesa': 'garçonete', 'reino': 'empresa', 'trono': 'presidência',
  },
  'Máfia': {
    'duque': 'chefão', 'duquesa': 'filha do chefão', 'príncipe': 'herdeiro da máfia', 'princesa': 'filha do don',
    'rei': 'don', 'rainha': 'viúva do don', 'cavaleiro': 'guarda-costas', 'plebeu': 'garçom',
    'plebeia': 'garçonete', 'conde': 'consigliere', 'condessa': 'esposa do consigliere', 'lorde': 'capo',
    'baile': 'jantar da família', 'castelo': 'mansão', 'criada': 'empregada', 'servo': 'motorista',
    'camponesa': 'florista', 'reino': 'cidade', 'trono': 'comando da família',
  },
  'Faroeste': {
    'duque': 'fazendeiro', 'duquesa': 'filha do fazendeiro', 'príncipe': 'herdeiro do rancho',
    'princesa': 'filha do barão', 'rei': 'barão do gado', 'rainha': 'dona do saloon', 'cavaleiro': 'xerife',
    'plebeu': 'vaqueiro', 'plebeia': 'professora da vila', 'conde': 'banqueiro', 'condessa': 'viúva rica',
    'lorde': 'pistoleiro', 'baile': 'festa da cidade', 'castelo': 'rancho', 'criada': 'cozinheira',
    'servo': 'ajudante', 'camponesa': 'lavadeira', 'reino': 'condado', 'trono': 'rancho',
  },
  'Fantasia': {
    'duque': 'lorde dragão', 'duquesa': 'feiticeira', 'príncipe': 'príncipe élfico', 'princesa': 'princesa élfica',
    'rei': 'rei dragão', 'rainha': 'rainha das fadas', 'cavaleiro': 'guardião', 'plebeu': 'aprendiz',
    'plebeia': 'curandeira', 'conde': 'mago', 'condessa': 'bruxa', 'lorde': 'senhor das sombras',
    'baile': 'festival da lua', 'castelo': 'fortaleza', 'criada': 'serva da torre', 'servo': 'escudeiro',
    'camponesa': 'herbalista', 'reino': 'reino encantado', 'trono': 'trono de cristal',
  },
  'Vikings': {
    'duque': 'jarl', 'duquesa': 'filha do jarl', 'príncipe': 'filho do jarl', 'princesa': 'filha do rei',
    'rei': 'rei viking', 'rainha': 'rainha viking', 'cavaleiro': 'guerreiro', 'plebeu': 'pescador',
    'plebeia': 'tecelã', 'conde': 'chefe do clã', 'condessa': 'vidente', 'lorde': 'senhor da guerra',
    'baile': 'banquete', 'castelo': 'salão do jarl', 'criada': 'serva', 'servo': 'remador',
    'camponesa': 'pastora', 'reino': 'fiorde', 'trono': 'trono de pedra',
  },
};

/// Cenários (o resto dos elementos conhecidos são pessoas).
const _lugares = {'baile', 'castelo', 'reino', 'trono'};

/// Canal narrativo: o mesmo enredo em cenários de outros países.
const mercadosNarrativos = [
  ('Brasil', 'pt', {
    'duque': 'barão do café', 'duquesa': 'sinhá', 'príncipe': 'filho do imperador', 'princesa': 'princesa imperial',
    'rei': 'imperador', 'rainha': 'imperatriz', 'cavaleiro': 'capitão da guarda', 'plebeu': 'tropeiro',
    'plebeia': 'costureira', 'conde': 'coronel', 'condessa': 'baronesa', 'baile': 'baile da Ilha Fiscal',
    'castelo': 'casarão da fazenda', 'reino': 'império',
  }),
  ('Estados Unidos', 'en', {
    'duque': 'magnata de Nova York', 'duquesa': 'herdeira de Manhattan', 'príncipe': 'herdeiro do petróleo',
    'princesa': 'debutante', 'rei': 'barão das ferrovias', 'rainha': 'dama da alta sociedade',
    'cavaleiro': 'cowboy', 'plebeu': 'imigrante', 'plebeia': 'costureira imigrante', 'conde': 'banqueiro',
    'baile': 'baile da Era Dourada', 'castelo': 'mansão da Quinta Avenida',
  }),
  ('México e América Latina', 'es', {
    'duque': 'hacendado', 'duquesa': 'filha do hacendado', 'príncipe': 'herdeiro da hacienda',
    'princesa': 'filha do governador', 'rei': 'general', 'rainha': 'esposa do general', 'cavaleiro': 'charro',
    'plebeu': 'peão', 'plebeia': 'camponesa', 'conde': 'governador', 'baile': 'festa da hacienda',
    'castelo': 'hacienda',
  }),
  ('Espanha', 'es', {
    'duque': 'nobre andaluz', 'duquesa': 'filha do marquês', 'príncipe': 'infante', 'princesa': 'infanta',
    'rei': 'rei de Castela', 'rainha': 'rainha de Castela', 'cavaleiro': 'toureiro', 'plebeu': 'ferreiro',
    'plebeia': 'florista', 'conde': 'marquês', 'baile': 'Feira de Sevilha', 'castelo': 'palácio de Granada',
  }),
  ('Reino Unido', 'en', {
    'duque': 'lorde escocês', 'duquesa': 'lady escocesa', 'príncipe': 'herdeiro do clã', 'princesa': 'filha do clã',
    'rei': 'chefe do clã', 'rainha': 'senhora do clã', 'cavaleiro': 'guerreiro das Highlands',
    'plebeu': 'pastor', 'plebeia': 'pastora', 'conde': 'laird', 'baile': 'baile das Highlands',
    'castelo': 'castelo escocês',
  }),
];

/// Aplica um dicionário de trocas num título. Devolve o título novo e as trocas feitas.
(String, List<String>) _aplicarTrocas(String titulo, Map<String, String> trocas) {
  var novo = titulo;
  final feitas = <String>[];
  trocas.forEach((de, para) {
    if (_contemPalavra(novo, de)) {
      novo = _trocarPalavra(novo, de, para);
      feitas.add('$de → $para');
    }
  });
  return (novo, feitas);
}

// ============================================================================
// 6) A análise
// ============================================================================

/// [idiomaOriginal] = idioma dos títulos antes da tradução (ex.: "ru").
AnaliseCanal analisarCanal(CanalComVideos dados, {String idiomaOriginal = ''}) {
  final videos = dados.videos.where((v) => v.views > 0).toList()
    ..sort((a, b) => b.views.compareTo(a.views));
  final ordenadas = videos.map((v) => v.views).toList()..sort();
  final mediana = ordenadas.isEmpty ? 1 : max(1, ordenadas[ordenadas.length ~/ 2]);
  double vezes(Video v) => v.views / mediana;

  // Outlier = vídeo com pelo menos 2x a mediana do canal.
  // Se nenhum chegar lá, usamos os 20% mais vistos.
  var outliers = videos.where((v) => v.views >= mediana * 2).toList();
  if (outliers.isEmpty && videos.isNotEmpty) {
    outliers = videos.take(max(1, videos.length ~/ 5)).toList();
  }
  final resto = videos.where((v) => !outliers.contains(v)).toList();

  final narrativo = _ehNarrativo(videos);
  final temas = _encontrarTemas(videos, mediana);
  final temasFortes = temas.where((t) => t.vezesMediana >= 1).take(10).toList();
  final temasFracos = (temas.where((t) => t.vezesMediana < 0.8).toList()
        ..sort((a, b) => a.vezesMediana.compareTo(b.vezesMediana)))
      .take(5)
      .toList();

  final dna = _dna(dados, outliers, resto);
  final idiomaCanal = idiomaOriginal.isNotEmpty ? idiomaOriginal : _idiomaPrincipal(dados);

  final r = narrativo
      ? _modoNarrativo(dados, outliers, temasFortes, vezes, idiomaCanal)
      : _modoTema(dados, outliers, temas, temasFortes, vezes, idiomaCanal);

  return AnaliseCanal(
    canal: dados.canal,
    videos: videos,
    outliers: outliers,
    medianaViews: mediana,
    idiomaOriginal: idiomaCanal,
    narrativo: narrativo,
    temasFortes: temasFortes,
    temasFracos: temasFracos,
    dna: dna,
    formatos: r.formatos,
    ideias: r.ideias,
    dobras: r.dobras,
    adaptacoes: r.adaptacoes,
  );
}

typedef _Partes = ({List<Formato> formatos, List<Ideia> ideias, List<Dobra> dobras, List<Adaptacao> adaptacoes});

/// Continuações dos maiores sucessos: o público já provou que quer mais.
List<Ideia> _continuacoes(List<Video> outliers, double Function(Video) vezes) => [
      for (final v in outliers.take(2))
        Ideia(
          titulo: '${v.titulo.replaceAll(RegExp(r'[.!?…]+$'), '')}: Parte 2',
          motivo: 'Continuação do vídeo que fez ${_x(vezes(v))} a mediana',
        ),
    ];

// ---------------------------------------------------------------------------
// Canal de TEMA: troca o assunto do título ("A verdade sobre [TEMA]")
// ---------------------------------------------------------------------------

/// Acha o tema no título. Para palavras comuns, leva junto o artigo antes
/// ("uma surpresa", "as múmias") e o complemento depois ("maldição do faraó").
RegExp _regexTema(Tema t) {
  const artigo = r'(?:(?:o|a|os|as|um|uma|uns|umas|the|el|la|los|las)\s+)?';
  const complemento = r'(?:\s+(?:de|do|da|dos|das|of|del)\s+\p{L}+)?';
  final miolo = RegExp.escape(t.nome);
  return RegExp(
    '(?<!\\p{L})$artigo$miolo${t.proprio ? '' : complemento}(?!\\p{L})',
    caseSensitive: false,
    unicode: true,
  );
}

_Partes _modoTema(CanalComVideos dados, List<Video> outliers, List<Tema> temas, List<Tema> temasFortes,
    double Function(Video) vezes, String idiomaCanal) {
  final formatos = <Formato>[];
  for (final v in outliers) {
    for (final t in temas) {
      if (!t.videos.contains(v)) continue;
      final modelo = v.titulo.replaceFirst(_regexTema(t), '[TEMA]');
      if (!modelo.contains('[TEMA]') || modelo.trim() == '[TEMA]') continue;
      if (formatos.any((f) => f.modelo == modelo)) break;
      formatos.add(Formato(
        modelo: modelo,
        origem: v,
        vezesMediana: vezes(v),
        temaOriginal: t,
        estrutura: estruturaDoTitulo(v.titulo),
      ));
      break;
    }
    if (formatos.length == 5) break;
  }

  // Ideias: formato que estourou + tema forte que ainda não usou esse formato.
  final ideias = <Ideia>[];
  for (final f in formatos.take(4)) {
    var usados = 0;
    for (final t in temasFortes) {
      if (t.chave == f.temaOriginal?.chave || t.videos.contains(f.origem)) continue;
      final titulo = _cap(f.modelo.replaceAll('[TEMA]', t.nome));
      if (ideias.any((i) => i.titulo == titulo)) continue;
      ideias.add(Ideia(
        titulo: titulo,
        motivo: 'Formato de "${f.origem.titulo}" (${_x(f.vezesMediana)}) + tema "${t.nome}" '
            '(${_x(t.vezesMediana)} em ${t.videos.length} vídeos)',
      ));
      if (++usados == 3) break;
    }
  }
  ideias.addAll(_continuacoes(outliers, vezes));

  // Dobra: o mesmo formato em outros nichos dark.
  final dobras = <Dobra>[];
  if (formatos.isNotEmpty) {
    final semente = dados.canal.id.hashCode.abs();
    var i = 0;
    for (final e in nichosParaDobra.entries) {
      final palavrasNicho = e.key.toLowerCase().split(' ');
      if (temasFortes.any((t) => palavrasNicho.contains(t.chave))) continue; // nicho do próprio canal
      final f = formatos[i % formatos.length];
      final tema = e.value[(semente + i) % e.value.length];
      dobras.add(Dobra(nicho: e.key, formato: f, titulo: _cap(f.modelo.replaceAll('[TEMA]', tema))));
      if (++i == 6) break;
    }
  }

  // Adaptação: o formato re-ancorado em referências de outro mercado.
  final adaptacoes = <Adaptacao>[];
  if (formatos.isNotEmpty) {
    for (final (mercado, idioma, refs) in mercados) {
      if (idioma == idiomaCanal && mercado != 'Reino Unido') continue; // mesmo mercado do canal
      adaptacoes.add(Adaptacao(
        mercado: mercado,
        idioma: idioma,
        referencias: refs,
        titulos: [
          for (var j = 0; j < min(2, formatos.length); j++)
            _cap(formatos[j].modelo.replaceAll('[TEMA]', refs[j])),
        ],
      ));
    }
  }
  return (formatos: formatos, ideias: ideias, dobras: dobras, adaptacoes: adaptacoes);
}

// ---------------------------------------------------------------------------
// Canal NARRATIVO: mantém o gancho e troca personagens/cenários
// ---------------------------------------------------------------------------

_Partes _modoNarrativo(CanalComVideos dados, List<Video> outliers, List<Tema> temasFortes,
    double Function(Video) vezes, String idiomaCanal) {
  // Ganchos: os outliers e, se forem poucos, os próximos vídeos acima da mediana.
  final ganchos = [...outliers];
  for (final v in dados.videos.toList()..sort((a, b) => b.views.compareTo(a.views))) {
    if (ganchos.length >= 5 || vezes(v) < 1) break;
    if (!ganchos.contains(v)) ganchos.add(v);
  }
  final formatos = [
    for (final v in ganchos.take(5))
      Formato(modelo: v.titulo, origem: v, vezesMediana: vezes(v), estrutura: estruturaDoTitulo(v.titulo)),
  ];

  // Elementos que podem ser trocados entre si: personagens e cenários conhecidos
  // (duque, princesa, baile…) que aparecem nos títulos do canal. Pessoa só troca
  // por pessoa, lugar só por lugar, e sempre do mesmo gênero.
  final conhecidos = dobrasDePersonagens.values.first.keys.toSet();
  final textoCanal = dados.videos.map((v) => v.titulo).join(' ');
  final elementos = <String, Tema?>{
    for (final p in conhecidos)
      if (_contemPalavra(textoCanal, p))
        p: temasFortes.where((t) => t.chave == p).firstOrNull,
  };
  bool mesmoTipo(String a, String b) =>
      _lugares.contains(a) == _lugares.contains(b) && _feminino(a) == _feminino(b);

  // Ideias: o gancho que estourou com um elemento trocado por outro do mesmo tipo.
  final ideias = <Ideia>[];
  for (final f in formatos.take(4)) {
    var usados = 0;
    final presentes = elementos.keys.where((e) => _contemPalavra(f.modelo, e)).toList();
    for (final de in presentes) {
      for (final para in elementos.keys) {
        if (para == de || _contemPalavra(f.modelo, para) || !mesmoTipo(de, para)) continue;
        final titulo = _trocarPalavra(f.modelo, de, para);
        if (ideias.any((i) => i.titulo == titulo)) continue;
        final t = elementos[para];
        ideias.add(Ideia(
          titulo: titulo,
          motivo: 'Gancho que fez ${_x(f.vezesMediana)} a mediana, trocando "$de" por "$para"'
              '${t == null ? '' : ' (${_x(t.vezesMediana)} em ${t.videos.length} vídeos)'}',
        ));
        if (++usados == 3) break;
      }
      if (usados == 3) break;
    }
  }
  ideias.addAll(_continuacoes(outliers, vezes));

  // Dobra: o mesmo enredo com os personagens de outro nicho.
  final dobras = <Dobra>[];
  for (final e in dobrasDePersonagens.entries) {
    for (final f in formatos) {
      final (titulo, trocas) = _aplicarTrocas(f.modelo, e.value);
      if (trocas.isEmpty) continue;
      dobras.add(Dobra(nicho: e.key, formato: f, titulo: titulo, trocas: trocas));
      break;
    }
  }

  // Adaptação: o mesmo enredo num cenário de outro país.
  final adaptacoes = <Adaptacao>[];
  for (final (mercado, idioma, trocas) in mercadosNarrativos) {
    if (idioma == idiomaCanal && mercado != 'Reino Unido') continue;
    final titulos = <String>[];
    final usadas = <String>{};
    for (final f in formatos) {
      final (titulo, feitas) = _aplicarTrocas(f.modelo, trocas);
      if (feitas.isEmpty) continue;
      titulos.add(titulo);
      usadas.addAll(feitas);
      if (titulos.length == 2) break;
    }
    if (titulos.isEmpty) continue;
    adaptacoes.add(Adaptacao(mercado: mercado, idioma: idioma, referencias: usadas.toList(), titulos: titulos));
  }

  return (formatos: formatos, ideias: ideias, dobras: dobras, adaptacoes: adaptacoes);
}

// ---------------------------------------------------------------------------

/// Junta nomes próprios, palavras e pares de palavras dos títulos e mede o
/// desempenho de cada um. Só conta o que aparece em 2 vídeos ou mais.
List<Tema> _encontrarTemas(List<Video> videos, int mediana) {
  final porChave = <String, List<Video>>{};
  final nomeDe = <String, String>{};
  final proprio = <String>{};

  for (final v in videos) {
    final achados = <String>{};
    for (final n in _nomesProprios(v.titulo)) {
      final k = n.toLowerCase();
      achados.add(k);
      nomeDe[k] = n;
      proprio.add(k);
    }
    for (final w in _palavrasEPares(v.titulo)) {
      achados.add(w);
      nomeDe.putIfAbsent(w, () => w);
    }
    for (final k in achados) {
      (porChave[k] ??= []).add(v);
    }
  }

  final temas = <Tema>[];
  porChave.forEach((k, vs) {
    if (vs.length < 2) return; // 1 vídeo só não prova nada
    temas.add(Tema(
      nome: nomeDe[k]!,
      chave: k,
      videos: vs,
      // Mediana de baixo (e não média): um único vídeo gigante não distorce o tema.
      vezesMediana: _medianaBaixa(vs.map((v) => v.views / mediana)),
      proprio: proprio.contains(k),
    ));
  });

  double nota(Tema t) => t.vezesMediana * (log(1 + t.videos.length) / ln2);
  temas.sort((a, b) {
    final c = nota(b).compareTo(nota(a));
    return c != 0 ? c : b.chave.length.compareTo(a.chave.length); // empate: o mais completo primeiro
  });

  // Junta repetições: "surpresa" e "inesperada" somem quando "surpresa inesperada"
  // cobre quase os mesmos vídeos.
  final finais = <Tema>[];
  for (final t in temas) {
    final repetido = finais.any((f) =>
        f.chave != t.chave &&
        (' ${f.chave} '.contains(' ${t.chave} ') || ' ${t.chave} '.contains(' ${f.chave} ')) &&
        f.videos.length >= t.videos.length * 0.7);
    if (!repetido) finais.add(t);
  }
  return finais;
}

List<Insight> _dna(CanalComVideos dados, List<Video> outliers, List<Video> resto) {
  final dna = <Insight>[];
  String n0(double x) => x.toStringAsFixed(0);

  // Estrutura dos ganchos: o que os títulos que estouraram fazem diferente.
  for (final nome in _estruturas.keys) {
    bool tem(Video v) => estruturaDoTitulo(v.titulo).contains(nome);
    final o = _pct(outliers, tem);
    final r = _pct(resto, tem);
    if (o == 0 && r == 0) continue;
    dna.add(Insight(
      nome,
      '${n0(o)}%',
      '${n0(r)}%',
      o >= r + 15
          ? 'Use: aparece bem mais nos vídeos que estouraram.'
          : o <= r - 15
              ? 'Os vídeos que estouraram usam menos isso.'
              : 'Não faz muita diferença neste canal.',
    ));
  }

  final tamOut = _media(outliers.map((v) => v.tituloOriginal.length));
  final tamResto = _media(resto.map((v) => v.tituloOriginal.length));
  dna.add(Insight(
    'Tamanho do título',
    '${n0(tamOut)} letras',
    '${n0(tamResto)} letras',
    tamOut > tamResto * 1.15
        ? 'Títulos mais longos e descritivos performam melhor.'
        : tamOut < tamResto * 0.85
            ? 'Títulos curtos e diretos performam melhor.'
            : 'O tamanho do título não faz muita diferença aqui.',
  ));

  bool temNumero(Video v) => RegExp(r'\d').hasMatch(v.tituloOriginal);
  final numOut = _pct(outliers, temNumero);
  final numResto = _pct(resto, temNumero);
  dna.add(Insight(
    'Números no título',
    '${n0(numOut)}%',
    '${n0(numResto)}%',
    numOut > numResto + 10
        ? 'Listas e números ("7 casos…", "em 1987…") puxam mais clique.'
        : 'Números não são o diferencial deste canal.',
  ));

  bool pergunta(Video v) => v.tituloOriginal.contains('?');
  final pOut = _pct(outliers, pergunta);
  final pResto = _pct(resto, pergunta);
  dna.add(Insight(
    'Título em pergunta',
    '${n0(pOut)}%',
    '${n0(pResto)}%',
    pOut > pResto + 10
        ? 'Perguntas geram curiosidade e funcionam bem aqui.'
        : 'Afirmações funcionam tão bem quanto ou melhor que perguntas.',
  ));

  bool caixaAlta(Video v) => RegExp(r'(?<!\p{L})\p{Lu}{4,}(?!\p{L})', unicode: true).hasMatch(v.tituloOriginal);
  final cOut = _pct(outliers, caixaAlta);
  final cResto = _pct(resto, caixaAlta);
  dna.add(Insight(
    'PALAVRA em maiúsculas',
    '${n0(cOut)}%',
    '${n0(cResto)}%',
    cOut > cResto + 10 ? 'Destacar uma palavra em CAIXA ALTA ajuda.' : 'Caixa alta não muda o resultado.',
  ));

  final dOut = _media(outliers.where((v) => v.duracaoSegundos > 0).map((v) => v.duracaoSegundos / 60));
  final dResto = _media(resto.where((v) => v.duracaoSegundos > 0).map((v) => v.duracaoSegundos / 60));
  if (dOut > 0) {
    dna.add(Insight(
      'Duração média',
      '${n0(dOut)} min',
      '${n0(dResto)} min',
      dOut > dResto * 1.2
          ? 'Vídeos mais longos estão vencendo: o público quer imersão.'
          : dOut < dResto * 0.8
              ? 'Vídeos mais curtos estão vencendo: corte enrolação.'
              : 'A duração não é o fator decisivo.',
    ));
  }

  final datas = dados.videos.map((v) => v.publicadoEm).toList()..sort();
  if (datas.length >= 2) {
    final dias = datas.last.difference(datas.first).inHours / 24 / (datas.length - 1);
    dna.add(Insight(
      'Frequência de postagem',
      '1 a cada ${dias.toStringAsFixed(1)} dias',
      '—',
      dias <= 2
          ? 'Ritmo alto: o canal aposta em volume.'
          : dias <= 7
              ? 'Ritmo semanal ou melhor: constante e sustentável.'
              : 'Ritmo lento: dá para competir postando com mais frequência.',
    ));
  }

  if (outliers.isNotEmpty) {
    const nomesDias = ['segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo'];
    final cont = List.filled(7, 0);
    for (final v in outliers) {
      cont[v.publicadoEm.toLocal().weekday - 1]++;
    }
    final melhor = cont.indexOf(cont.reduce(max));
    dna.add(Insight(
      'Dia dos outliers',
      nomesDias[melhor],
      '—',
      '${cont[melhor]} de ${outliers.length} vídeos que estouraram saíram numa ${nomesDias[melhor]}.',
    ));
  }
  return dna;
}

String _idiomaPrincipal(CanalComVideos d) {
  final cont = <String, int>{};
  for (final v in d.videos) {
    if (v.idioma.length >= 2) {
      final l = v.idioma.substring(0, 2).toLowerCase();
      cont[l] = (cont[l] ?? 0) + 1;
    }
  }
  if (cont.isNotEmpty) return (cont.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  return switch (d.canal.pais) {
    'BR' || 'PT' => 'pt',
    'ES' || 'MX' || 'AR' || 'CO' || 'CL' => 'es',
    'RU' => 'ru',
    _ => 'en',
  };
}

// ============================================================================
// 7) Modo demo
// ============================================================================

/// Canal FICTÍCIO para o app funcionar sem chave da API.
/// Se o texto tiver "romance", gera um canal de histórias narradas; senão, um canal de temas.
CanalComVideos gerarCanalDemo(String entrada) {
  final ref = interpretarEntradaCanal(entrada);
  final nome = (ref.handle ?? ref.busca ?? 'Canal Exemplo').replaceFirst('@', '');
  final rnd = Random(nome.toLowerCase().hashCode);
  final romance = nome.toLowerCase().contains('romance');

  // "novo" no nome: simula um canal recém-criado, ainda sem vídeos.
  if (nome.toLowerCase().contains('novo')) {
    return CanalComVideos(
      canal: Canal(
        id: 'demo_novo',
        nome: nome,
        pais: 'BR',
        avatarUrl: '',
        criadoEm: DateTime.now().subtract(const Duration(days: 12)),
        inscritos: 3,
        views: 0,
        totalVideos: 0,
        videos: const [],
        descricao: 'Histórias reais de traição, casamento e vingança familiar, narradas.',
      ),
      videos: const [],
    );
  }

  final inscritos = 20000 + rnd.nextInt(300000);
  final videos = <Video>[];
  for (var i = 0; i < 40; i++) {
    final String titulo;
    final double bonus;
    if (romance) {
      const homens = ['duque', 'príncipe', 'cavaleiro', 'conde', 'rei'];
      const mulheres = ['duquesa', 'princesa', 'condessa', 'rainha'];
      const lugares = ['baile', 'casamento', 'castelo'];
      const modelos = [
        'Todos RIRAM quando o {m} estendeu a mão para mim... Mas assim que ouviram meu NOME, o salão congelou!',
        '"Você é pobre demais para mim" - disse o {m}... Mas no {l} ele descobriu quem eu era',
        'Fui obrigada a casar com o {m}... Mas na noite do {l}, ele fez algo que ninguém esperava',
        'A {f} humilhou a criada no {l}... Mas não sabia que ela era a herdeira perdida',
        'O {m} me ignorou durante anos... Até que me viu no {l} com outro',
      ];
      final m = homens[rnd.nextInt(homens.length)];
      final l = lugares[rnd.nextInt(lugares.length)];
      titulo = modelos[rnd.nextInt(modelos.length)]
          .replaceAll('{m}', m)
          .replaceAll('{f}', mulheres[rnd.nextInt(mulheres.length)])
          .replaceAll('{l}', l);
      // Histórias com "duque" e "baile" estouram mais, para a análise ter o que achar.
      bonus = (m == 'duque' || titulo.contains('baile')) ? 3 + rnd.nextDouble() * 5 : 1.0;
    } else {
      const temas = [
        'Tutancâmon', 'Cleópatra', 'Ramsés II', 'a Esfinge', 'as múmias', 'a maldição do faraó',
        'as pirâmides', 'Atlântida',
      ];
      const modelos = [
        'A verdade sobre {t}',
        '7 segredos sobre {t}',
        '{T}: o mistério de 3000 anos',
        'Durma ouvindo: tudo sobre {t}',
        'O que ninguém te contou sobre {t}?',
        'Por que os cientistas temem {t}?',
      ];
      final t = temas[rnd.nextInt(temas.length)];
      titulo = modelos[rnd.nextInt(modelos.length)].replaceAll('{t}', t).replaceAll('{T}', _cap(t));
      bonus = (t.contains('maldição') || t.contains('múmias')) ? 4 + rnd.nextDouble() * 6 : 1.0;
    }
    videos.add(Video(
      id: 'demo_dobra_$i',
      titulo: titulo,
      canalId: 'demo_dobra',
      canalNome: nome,
      thumbnailUrl: '',
      publicadoEm: DateTime.now().subtract(Duration(days: i * 3 + rnd.nextInt(2))),
      views: (inscritos * (0.2 + rnd.nextDouble() * 1.2) * bonus).round(),
      idioma: 'pt',
      inscritosCanal: inscritos,
      duracaoSegundos: ((bonus > 1 ? 25 : 12) + rnd.nextInt(10)) * 60,
    ));
  }
  final views = videos.fold<int>(0, (s, v) => s + v.views) * 3;
  return CanalComVideos(
    canal: Canal(
      id: 'demo_dobra',
      nome: nome,
      pais: 'BR',
      avatarUrl: '',
      criadoEm: DateTime.now().subtract(const Duration(days: 400)),
      inscritos: inscritos,
      views: views,
      totalVideos: 120,
      videos: videos,
    ),
    videos: videos,
  );
}
