import 'dart:math';

import '../analise.dart';
import '../models.dart';
import 'gemini.dart';
import 'ia_dobra.dart' show compactoTexto;

// ============================================================================
// Estudo sincero do nicho com IA (Niche Finder)
//
// O app manda para a IA os números reais da busca no YouTube (idade, inscritos,
// vídeos, views por mês e os vídeos que apareceram) e pede um veredito honesto:
// dá para um canal NOVO entrar nesse nicho? Quem é oportunidade de verdade e
// quem já é um canal grande e consolidado?
// ============================================================================

class CanalCitado {
  CanalCitado({required this.canal, required this.motivo, this.oQueCopiar = ''});
  final String canal;
  final String motivo;
  final String oQueCopiar;
}

class BrechaNicho {
  BrechaNicho({required this.ideia, required this.evidencia});
  final String ideia;
  final String evidencia;
}

class EstudoNicho {
  EstudoNicho({
    required this.nota,
    required this.veredito,
    required this.resumo,
    required this.saturacao,
    required this.oportunidades,
    required this.consolidados,
    required this.brechas,
    required this.comoEntrar,
    required this.riscos,
    this.modelo = '',
  });

  final int nota; // 0 a 10: chance de um canal novo dar certo
  final String veredito; // "vale", "talvez" ou "não vale"
  final String resumo;
  final String saturacao;
  final List<CanalCitado> oportunidades;
  final List<CanalCitado> consolidados;
  final List<BrechaNicho> brechas;
  final List<String> comoEntrar;
  final List<String> riscos;
  final String modelo;

  factory EstudoNicho.fromJson(Map<String, dynamic> j, {String modelo = ''}) {
    String s(dynamic x) => (x ?? '').toString().trim();
    List<Map<String, dynamic>> l(String k) =>
        [for (final x in (j[k] as List?) ?? const []) if (x is Map) Map<String, dynamic>.from(x)];
    List<String> ls(String k) => [for (final x in (j[k] as List?) ?? const []) if (s(x).isNotEmpty) s(x)];
    final nota = j['nota'] is num ? (j['nota'] as num).round() : int.tryParse(s(j['nota'])) ?? 0;
    return EstudoNicho(
      modelo: modelo,
      nota: nota.clamp(0, 10),
      veredito: s(j['veredito']),
      resumo: s(j['resumo']),
      saturacao: s(j['saturacao']),
      oportunidades: [
        for (final c in l('oportunidades'))
          CanalCitado(canal: s(c['canal']), motivo: s(c['motivo']), oQueCopiar: s(c['oQueCopiar']))
      ],
      consolidados: [for (final c in l('consolidados')) CanalCitado(canal: s(c['canal']), motivo: s(c['motivo']))],
      brechas: [for (final b in l('brechas')) BrechaNicho(ideia: s(b['ideia']), evidencia: s(b['evidencia']))],
      comoEntrar: ls('comoEntrar'),
      riscos: ls('riscos'),
    );
  }
}

Map<String, dynamic> _str() => {'type': 'STRING'};
Map<String, dynamic> _arr(Map<String, dynamic> i) => {'type': 'ARRAY', 'items': i};
Map<String, dynamic> _obj(Map<String, Map<String, dynamic>> p) =>
    {'type': 'OBJECT', 'properties': p, 'required': p.keys.toList()};

final esquemaNicho = _obj({
  'nota': {'type': 'INTEGER'},
  'veredito': _str(),
  'resumo': _str(),
  'saturacao': _str(),
  'oportunidades': _arr(_obj({'canal': _str(), 'motivo': _str(), 'oQueCopiar': _str()})),
  'consolidados': _arr(_obj({'canal': _str(), 'motivo': _str()})),
  'brechas': _arr(_obj({'ideia': _str(), 'evidencia': _str()})),
  'comoEntrar': _arr(_str()),
  'riscos': _arr(_str()),
});

String _idade(Canal c) {
  final meses = c.diasDeCanal / 30.4;
  return meses < 24 ? '${meses.round()} meses' : '${(meses / 12).toStringAsFixed(1)} anos';
}

/// Números gerais da busca que ajudam a IA a não "achar" nada.
String resumoNumerico(List<Canal> canais, List<Video> videos) {
  if (canais.isEmpty) return 'Nenhum canal encontrado.';
  final inscritos = canais.map((c) => c.inscritos).toList()..sort();
  final novos = canais.where((c) => c.diasDeCanal <= 365).length;
  final pequenos = canais.where((c) => c.inscritos < 50000).length;
  final grandes = canais.where((c) => c.inscritos >= limiteConsolidado).length;
  final top = [...videos]..sort((a, b) => b.views.compareTo(a.views));
  final top10 = top.take(10).toList();
  final top10Pequenos = top10.where((v) => v.inscritosCanal < 50000).length;
  return '''
- Canais encontrados: ${canais.length}
- Mediana de inscritos: ${compactoTexto(inscritos[inscritos.length ~/ 2])}
- Canais com até 1 ano: $novos de ${canais.length}
- Canais pequenos (< 50 mil inscritos): $pequenos de ${canais.length}
- Canais grandes (500 mil+ inscritos): $grandes de ${canais.length}
- Dos 10 vídeos mais vistos da busca, $top10Pequenos são de canais pequenos (< 50 mil inscritos)''';
}

String montarPromptNicho({
  required String termo,
  required int dias,
  required List<Canal> canais,
  required List<Video> videos,
}) {
  final ordenados = [...canais]..sort((a, b) => b.inscritos.compareTo(a.inscritos));
  final linhas = [
    for (final c in ordenados.take(40))
      '- "${c.nome}" (${c.pais.isEmpty ? '?' : c.pais}): ${_idade(c)} de canal · '
          '${compactoTexto(c.inscritos)} inscritos · ${c.totalVideos} vídeos · '
          '${compactoTexto(c.viewsPorMes.round())} views/mês · ${compactoTexto(c.viewsPorVideo.round())} views/vídeo · '
          'aba do app: ${c.categoria?.name ?? 'nenhuma'}\n'
          '${[
        for (final v in c.videos.take(3))
          '    vídeo na busca: "${v.titulo}" — ${compactoTexto(v.views)} views '
              '(${(v.views / max(100, c.inscritos)).toStringAsFixed(1)}x os inscritos)'
      ].join('\n')}',
  ];

  return '''
Você é um consultor SINCERO de canais "dark" do YouTube (sem rosto, com narração).
Alguém quer CRIAR UM CANAL NOVO no nicho "$termo" e pediu um estudo honesto com base na busca real abaixo
(vídeos mais vistos dos últimos $dias dias no YouTube). Responda em português do Brasil.

NÚMEROS DA BUSCA:
${resumoNumerico(canais, videos)}

CANAIS (do maior para o menor):
${linhas.join('\n')}

REGRAS:
- Seja sincero. Se o nicho é dominado por canais grandes e antigos, diga isso claramente e dê nota baixa.
  Não tente agradar.
- Canal com 500 mil+ inscritos, muitos anos ou centenas de vídeos é CONSOLIDADO: é uma realidade, NÃO um potencial.
  Coloque esses em "consolidados" explicando por que um novato não deve se comparar com eles.
- "oportunidades" só pode ter canais NOVOS ou PEQUENOS (poucos meses, poucos vídeos ou poucos inscritos) que
  mesmo assim conseguem views: eles são a prova de que um canal novo consegue entrar. Se não houver nenhum,
  deixe a lista vazia e diga isso no resumo. "motivo" cita os números do canal; "oQueCopiar" diz o que
  esse canal faz (formato, tema, título) que um novato pode usar.
- Use SÓ os dados acima. Não invente números, canais nem tendências.
- "nota": 0 a 10 para a chance de um canal novo crescer nesse nicho HOJE.
- "veredito": exatamente "vale", "talvez" ou "não vale".
- "resumo": 3 a 4 frases com o diagnóstico e os números que o sustentam.
- "saturacao": quão concorrido está, com números (quantos grandes, quantos pequenos, quem leva as views).
- "brechas": 3 a 5 subtemas ou ângulos com demanda e pouca concorrência, cada um com a evidência da busca.
  Se não houver evidência, não invente.
- "comoEntrar": 4 a 6 passos práticos e específicos para os primeiros 30 vídeos (formato, duração, frequência,
  tipo de título), baseados nos canais pequenos que funcionam.
- "riscos": 2 a 4 riscos reais (ex.: dependência de um único tema, canais grandes dominando, política do YouTube
  sobre conteúdo repetitivo/IA).
''';
}

Future<EstudoNicho> estudarNicho(
  Gemini ia, {
  required String termo,
  required int dias,
  required List<Canal> canais,
  required List<Video> videos,
  void Function(String)? aviso,
}) async {
  if (canais.isEmpty) throw ErroIA('Faça uma busca com resultados antes de pedir o estudo.');
  final json = await ia.gerarJson(
    montarPromptNicho(termo: termo, dias: dias, canais: canais, videos: videos),
    esquemaNicho,
    temperatura: 0.4,
    aviso: aviso,
  );
  return EstudoNicho.fromJson(json, modelo: await ia.modelo());
}
