import 'dart:math';

import '../models.dart';
import 'dados_demo.dart';
import 'gemini.dart';
import 'ia_dobra.dart';
import 'tradutor.dart';
import 'youtube_service.dart';

// ============================================================================
// Dobra de Nicho para canal SEM vídeos
//
// Sem vídeos não há o que medir no próprio canal. Então:
// 1) PERFIL: a IA lê o nome e a descrição do canal (e o que o usuário contar)
//    e define o nicho e os termos que o público digita no YouTube.
// 2) CONCORRENTES: o app busca esses termos no YouTube e separa os vídeos que
//    mais superaram o tamanho do canal que os postou.
// 3) ESTUDO: a IA estuda os concorrentes (padrões, anatomia dos ganchos, quem
//    inspirar) e escreve 25 ideias para os PRIMEIROS vídeos do canal.
// 4) e 5) As mesmas etapas de mercados + seleção com gabarito do canal com vídeos.
// ============================================================================

class PerfilNicho {
  PerfilNicho({
    required this.nicho,
    required this.publico,
    required this.idioma,
    required this.regiao,
    required this.termos,
  });
  final String nicho;
  final String publico;
  final String idioma;
  final String regiao;
  final List<String> termos;
}

String _s(dynamic x) => (x ?? '').toString().trim();

Map<String, dynamic> _str() => {'type': 'STRING'};
Map<String, dynamic> _arr(Map<String, dynamic> i) => {'type': 'ARRAY', 'items': i};
Map<String, dynamic> _obj(Map<String, Map<String, dynamic>> p) =>
    {'type': 'OBJECT', 'properties': p, 'required': p.keys.toList()};

final esquemaPerfil = _obj({
  'nicho': _str(),
  'publico': _str(),
  'idioma': _str(),
  'regiao': _str(),
  'termos': _arr(_str()),
});

/// O estudo do canal novo tem tudo do estudo normal + os concorrentes para se inspirar.
final esquemaEstudoNovo = () {
  final e = Map<String, dynamic>.from(esquemaEstudo);
  final props = Map<String, dynamic>.from(e['properties'] as Map);
  props['concorrentes'] = _arr(_obj({'canal': _str(), 'motivo': _str(), 'oQueCopiar': _str()}));
  e['properties'] = props;
  e['required'] = [...(e['required'] as List), 'concorrentes'];
  return e;
}();

PerfilNicho lerPerfil(Map<String, dynamic> j) => PerfilNicho(
      nicho: _s(j['nicho']),
      publico: _s(j['publico']),
      idioma: _s(j['idioma']).toLowerCase(),
      regiao: _s(j['regiao']).toUpperCase(),
      termos: [for (final t in (j['termos'] as List?) ?? const []) if (_s(t).isNotEmpty) _s(t)].take(3).toList(),
    );

String montarPromptPerfil(Canal c, {String descricaoUsuario = ''}) => '''
Você é um estrategista de canais "dark" do YouTube. Um canal NOVO, ainda sem vídeos, quer descobrir o nicho dele
e com quem vai concorrer. Responda em português do Brasil.

NOME DO CANAL: ${c.nome}
PAÍS: ${c.pais.isEmpty ? 'não informado' : c.pais}
DESCRIÇÃO DO CANAL: ${c.descricao.trim().isEmpty ? '(vazia)' : c.descricao.trim()}
${descricaoUsuario.trim().isEmpty ? '' : 'O DONO DO CANAL DIZ: ${descricaoUsuario.trim()}'}

O QUE DEVOLVER:
- "nicho": o nicho em 1 frase específica (ex.: "histórias narradas de traição e vingança em casamentos",
  não só "drama"). Se as informações forem poucas, use o nome do canal e diga a suposição.
- "publico": quem deve assistir e o que busca.
- "idioma": código do idioma em que o canal vai publicar (pt, en, es…); se não der para saber, use o do país.
- "regiao": código do país principal (BR, US, MX…).
- "termos": 3 buscas CURTAS (2 a 4 palavras) e diferentes entre si, no idioma do canal, que o público
  digitaria no YouTube para achar esse tipo de vídeo. Elas serão usadas para achar os concorrentes.
''';

/// Os vídeos de concorrentes que mais superaram o tamanho do próprio canal
/// (no máximo 3 por canal, para não ficar só um concorrente).
List<Video> referenciasDoNicho(List<Video> videos, {int max = 30}) {
  final bons = videos.where((v) => v.views >= 5000).toList()
    ..sort((a, b) => b.multiplicador.compareTo(a.multiplicador));
  final porCanal = <String, int>{};
  final saida = <Video>[];
  for (final v in bons) {
    final n = porCanal[v.canalId] ?? 0;
    if (n >= 3) continue;
    porCanal[v.canalId] = n + 1;
    saida.add(v);
    if (saida.length >= max) break;
  }
  return saida;
}

String _idade(Canal c) {
  final meses = c.diasDeCanal / 30.4;
  return meses < 24 ? '${meses.round()} meses' : '${(meses / 12).toStringAsFixed(1)} anos';
}

/// Contexto do nicho (usado nas etapas de estudo e de seleção).
String contextoNicho(Canal canal, PerfilNicho perfil, List<Video> refs, List<Canal> canais) {
  final porId = {for (final c in canais) c.id: c};
  final usados = <String>{};
  final linhasCanais = <String>[];
  for (final v in refs) {
    final c = porId[v.canalId];
    if (c == null || !usados.add(c.id)) continue;
    linhasCanais.add('- "${c.nome}": ${_idade(c)} de canal · ${compactoTexto(c.inscritos)} inscritos · '
        '${c.totalVideos} vídeos · ${compactoTexto(c.viewsPorMes.round())} views/mês');
    if (linhasCanais.length >= 15) break;
  }
  final linhasVideos = [
    for (final v in refs)
      '- ${compactoTexto(v.views)} views (${v.multiplicador.toStringAsFixed(1)}x os inscritos do canal) · '
          '${v.canalNome}\n  "${v.titulo}"${v.foiTraduzido ? '\n  original: "${v.tituloOriginal}"' : ''}',
  ];
  return '''
CANAL NOVO (ainda sem vídeos): ${canal.nome}
Nicho: ${perfil.nicho}
Público: ${perfil.publico}
Idioma do canal: ${perfil.idioma} · país: ${perfil.regiao}
Buscas feitas no YouTube para achar os concorrentes: ${perfil.termos.map((t) => '"$t"').join(', ')}

CONCORRENTES QUE APARECERAM COM VÍDEOS FORTES:
${linhasCanais.isEmpty ? '(nenhum)' : linhasCanais.join('\n')}

VÍDEOS DOS CONCORRENTES QUE MAIS ESTOURARAM nos últimos 12 meses
(views ÷ inscritos do canal que postou; quanto maior, mais o TÍTULO/tema puxou views de fora):
${linhasVideos.isEmpty ? '(nenhum)' : linhasVideos.join('\n')}''';
}

String montarPromptEstudoNovo(String contexto, PerfilNicho perfil, {String foco = ''}) => '''
Você é um estrategista de canais "dark" do YouTube (canais sem rosto, com narração e imagens).
Um canal NOVO, sem nenhum vídeo, vai entrar no nicho abaixo. Estude os CONCORRENTES reais e planeje os
primeiros vídeos. Use SÓ os dados abaixo. Responda em português do Brasil.

$contexto
${foco.trim().isEmpty ? '' : '\nPEDIDO DO USUÁRIO (priorize isto): ${foco.trim()}\n'}
$gabaritoIdeias

O QUE DEVOLVER:
- "resumo": 2 a 3 frases: o que está funcionando no nicho e qual o caminho para um canal novo entrar.
- "publico": quem assiste e qual desejo/emoção esses vídeos entregam.
- "padroes": 4 a 6 padrões dos vídeos de concorrentes que mais estouraram. "evidencia" cita títulos,
  canais e números da lista; "porque" explica a psicologia.
- "anatomia": desmonte os 5 títulos de concorrentes com maior "x os inscritos": "gatilho", "conflito",
  "lacuna" (a pergunta que obriga o clique), "palavrasFortes" (como aparecem) e "porqueFunciona".
- "concorrentes": 3 a 5 canais da lista que um novato deve estudar. Dê preferência a canais PEQUENOS ou
  NOVOS que mesmo assim estouram (prova de que dá para entrar). "motivo" com os números do canal;
  "oQueCopiar" diz o que dá para usar (formato, tema, estrutura de título) sem copiar o vídeo.
- "candidatas": 25 títulos para os PRIMEIROS vídeos do canal, seguindo o gabarito. Não copie títulos dos
  concorrentes: use a ESTRUTURA que funciona com histórias, personagens e revelações novas.
  "angulo" diz o que é novo; "baseadoEm" cita o título ou padrão do concorrente que inspirou.
- "dobras": 6 títulos levando a estrutura que mais funciona no nicho para 6 nichos dark diferentes
  (sub-nichos ou nichos vizinhos que o canal pode testar depois). "comoAdaptar" diz o que mudou.
- "mercados": 3 países DIFERENTES de ${perfil.regiao.isEmpty ? 'o país do canal' : perfil.regiao} onde esse tipo de vídeo tem público.
  "regiao" é o código do país, "idioma" o código do idioma e "termoBusca" um termo CURTO no idioma local.
- "evitar": 3 armadilhas para um canal novo nesse nicho, com base nos dados (ex.: temas dominados por
  canais gigantes, formatos que só funcionam para quem já tem público).
''';

/// Procura os concorrentes no YouTube (ou dados de exemplo, no modo demo).
Future<({List<Video> videos, List<Canal> canais})> buscarConcorrentes(
  PerfilNicho perfil,
  YouTubeService? youtube, {
  void Function(String)? aviso,
}) async {
  final videos = <String, Video>{};
  final canais = <String, Canal>{};
  for (final termo in perfil.termos) {
    aviso?.call('Etapa 2 de 5: procurando concorrentes no YouTube ("$termo")…');
    try {
      final r = youtube == null
          ? gerarDemo(termo, dias: 365)
          : await youtube.buscar(
              termo: termo,
              dias: 365,
              idioma: perfil.idioma.isEmpty ? null : perfil.idioma,
              regiao: RegExp(r'^[A-Z]{2}$').hasMatch(perfil.regiao) ? perfil.regiao : null,
              maxResultados: 25,
            );
      for (final v in r.videos) {
        videos[v.id] = v;
      }
      for (final c in r.canais) {
        canais[c.id] = c;
      }
    } catch (_) {
      // Uma busca que falha não derruba as outras.
    }
  }
  return (videos: videos.values.toList(), canais: canais.values.toList());
}

/// Liga o nome que a IA citou ao canal real (para abrir no YouTube e mostrar os números).
Canal? acharCanal(String nome, List<Canal> canais) {
  final n = nome.toLowerCase().replaceAll('"', '').trim();
  for (final c in canais) {
    if (c.nome.toLowerCase() == n) return c;
  }
  for (final c in canais) {
    final x = c.nome.toLowerCase();
    if (x.length >= 4 && (n.contains(x) || x.contains(n))) return c;
  }
  return null;
}

/// As 5 etapas juntas.
Future<ResultadoIA> analisarCanalNovo(
  Gemini ia,
  Canal canal, {
  String foco = '',
  YouTubeService? youtube,
  Tradutor? tradutor,
  void Function(String)? aviso,
}) async {
  aviso?.call('Etapa 1 de 5: a IA está entendendo o nicho do canal…');
  final perfil = lerPerfil(await ia.gerarJson(
    montarPromptPerfil(canal, descricaoUsuario: foco),
    esquemaPerfil,
    temperatura: 0.3,
    aviso: aviso,
  ));
  if (perfil.termos.isEmpty) {
    throw ErroIA('A IA não conseguiu definir o nicho. Escreva no campo abaixo sobre o que é o canal e tente de novo.');
  }

  final busca = await buscarConcorrentes(perfil, youtube, aviso: aviso);
  var refs = referenciasDoNicho(busca.videos);
  if (refs.isEmpty) {
    throw ErroIA('Não achei vídeos de concorrentes para "${perfil.termos.join('", "')}". '
        'Descreva o nicho com outras palavras no campo abaixo e tente de novo.');
  }

  // Títulos de concorrentes em outro idioma vão traduzidos para a IA.
  if (perfil.idioma.isNotEmpty && perfil.idioma != 'pt') {
    try {
      final t = await (tradutor ?? Tradutor()).traduzir([for (final v in refs) v.titulo]);
      refs = [for (var i = 0; i < refs.length; i++) refs[i].comTitulo(t.textos[i])];
    } catch (_) {}
  }

  final contexto = contextoNicho(canal, perfil, refs, busca.canais);

  aviso?.call('Etapa 3 de 5: a IA está estudando ${min(refs.length, 30)} vídeos de concorrentes e escrevendo 25 ideias…');
  final json = await ia.gerarJson(montarPromptEstudoNovo(contexto, perfil, foco: foco), esquemaEstudoNovo, aviso: aviso);
  final estudo = EstudoIA.fromJson(json);
  if (estudo.candidatas.isEmpty) {
    throw ErroIA('A IA devolveu uma resposta vazia. Clique em "Gerar de novo".');
  }
  final concorrentes = [
    for (final c in (json['concorrentes'] as List?) ?? const [])
      if (c is Map && _s(c['canal']).isNotEmpty)
        ConcorrenteIA(
          nome: _s(c['canal']),
          motivo: _s(c['motivo']),
          oQueCopiar: _s(c['oQueCopiar']),
          canal: acharCanal(_s(c['canal']), busca.canais),
        )
  ];

  final sel = await selecionarEAdaptar(ia, estudo, contexto,
      foco: foco,
      youtube: youtube,
      tradutor: tradutor,
      aviso: aviso,
      etapa2: 'Etapa 4 de 5',
      etapa3: 'Etapa 5 de 5');

  return ResultadoIA(
    resumo: estudo.resumo,
    publico: estudo.publico.isNotEmpty ? estudo.publico : perfil.publico,
    padroes: estudo.padroes,
    anatomia: estudo.anatomia,
    ideias: sel.ideias,
    dobras: estudo.dobras,
    adaptacoes: sel.adaptacoes,
    evitar: estudo.evitar,
    candidatas: estudo.candidatas.length,
    modelo: await ia.modelo(),
    nicho: perfil.nicho,
    termos: perfil.termos,
    concorrentes: concorrentes,
    referencias: refs,
  );
}
