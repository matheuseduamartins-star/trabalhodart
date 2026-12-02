import 'dart:math';

import 'models.dart';

/// Acima disso o canal já é uma realidade, não um "potencial": nunca entra nas abas.
const limiteConsolidado = 500000; // inscritos
const limiteVideosConsolidado = 500;

/// Quantas vezes o melhor vídeo do canal NESTA busca superou os inscritos.
/// Mostra se o algoritmo está entregando os vídeos de AGORA para gente de fora.
double melhorMultiplicador(Canal c) {
  var m = 0.0;
  for (final v in c.videos) {
    final x = v.views / max(100, c.inscritos);
    if (x > m) m = x;
  }
  return m;
}

/// Regras que decidem em qual aba cada canal entra.
/// Todas pensam em quem vai COMEÇAR um canal: o que importa é o nicho estar
/// funcionando para canais novos e pequenos, não achar canais que já são grandes.
/// A ordem importa: o canal fica na primeira regra que ele cumprir.
Categoria? classificarCanal(Canal c) {
  if (c.inscritos >= limiteConsolidado || c.totalVideos > limiteVideosConsolidado) return null;
  final anos = c.diasDeCanal / 365;

  // Canal novo (até 6 meses) com muitas views por mês.
  if (c.diasDeCanal <= 180 && c.viewsPorMes >= 300000) {
    return Categoria.explodindo;
  }
  // Canal de até 1 ano crescendo bem.
  if (c.diasDeCanal <= 365 && c.viewsPorMes >= 100000) {
    return Categoria.subindoRapido;
  }
  // Canal pequeno cujo vídeo RECENTE teve 5x+ mais views que os inscritos:
  // o algoritmo está mostrando esse assunto para quem não conhece o canal.
  if (c.inscritos < 100000 && anos <= 3 && melhorMultiplicador(c) >= 5) {
    return Categoria.altaTracao;
  }
  // Canal novo e pequeno, com poucos vídeos, que já tem boa média:
  // prova de que dá para entrar no nicho agora.
  if (c.inscritos < 50000 &&
      c.totalVideos <= 80 &&
      anos <= 2 &&
      (c.viewsPorVideo >= 3000 || melhorMultiplicador(c) >= 2)) {
    return Categoria.potencialForte;
  }
  return null;
}

const Map<Categoria, String> criterios = {
  Categoria.explodindo: 'Canal com até 6 meses e 300 mil+ views por mês',
  Categoria.subindoRapido: 'Canal com até 1 ano e 100 mil+ views por mês',
  Categoria.altaTracao: 'Canal com menos de 100 mil inscritos e até 3 anos cujo vídeo recente '
      'teve 5x+ mais views que os inscritos',
  Categoria.potencialForte: 'Canal com até 2 anos, menos de 50 mil inscritos e até 80 vídeos '
      'que já faz 3 mil+ views por vídeo',
};

/// 1x os inscritos = 50 pontos, 10x = 75, 100x = 99.
int calcularScoreViral(double multiplicador) {
  if (multiplicador <= 0) return 1;
  final s = 50 + 25 * log(multiplicador) / ln10;
  return s.clamp(1, 99).round();
}

class ResumoNicho {
  ResumoNicho({
    required this.canais,
    required this.oportunidades,
    required this.pctEmAlta,
    required this.competicao,
    required this.medianaInscritos,
  });

  final int canais;
  final int oportunidades;
  final double pctEmAlta;
  final String competicao;
  final int medianaInscritos;
}

ResumoNicho resumir(List<Canal> canais) {
  if (canais.isEmpty) {
    return ResumoNicho(
        canais: 0, oportunidades: 0, pctEmAlta: 0, competicao: '—', medianaInscritos: 0);
  }
  final oportunidades = canais.where((c) => c.categoria != null).length;
  final emAlta = canais
      .where((c) =>
          c.categoria == Categoria.explodindo || c.categoria == Categoria.subindoRapido)
      .length;

  // Mediana de inscritos: se os canais que dominam o nicho são pequenos,
  // a competição é baixa.
  final inscritos = canais.map((c) => c.inscritos).toList()..sort();
  final mediana = inscritos[inscritos.length ~/ 2];
  final competicao = mediana < 10000
      ? 'Baixa'
      : mediana < 100000
          ? 'Média'
          : 'Alta';

  return ResumoNicho(
    canais: canais.length,
    oportunidades: oportunidades,
    pctEmAlta: emAlta * 100 / canais.length,
    competicao: competicao,
    medianaInscritos: mediana,
  );
}
