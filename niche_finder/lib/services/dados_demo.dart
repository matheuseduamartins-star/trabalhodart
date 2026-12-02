import 'dart:math';

import '../models.dart';

/// Gera dados de EXEMPLO (fictícios) para o app funcionar sem chave da API,
/// por exemplo na apresentação do trabalho sem internet.
ResultadoBusca gerarDemo(String termo, {int dias = 7}) {
  final tema = termo.trim().isEmpty ? 'mistérios' : termo.trim();
  final rnd = Random(tema.toLowerCase().hashCode ^ dias);

  final nomes = [
    'Noites de $tema', '$tema Explicado', 'Arquivo $tema', '$tema em 10 Minutos',
    'O Lado Sombrio de $tema', 'Contos de $tema', '$tema Brasil', 'Dossiê $tema',
    'Histórias de $tema', '$tema Sem Filtro', 'Diário de $tema', 'Canal $tema',
  ];
  final titulos = [
    'O caso de $tema que ninguém conseguiu explicar',
    'A verdade escondida sobre $tema',
    '10 fatos sombrios sobre $tema',
    '$tema: a história completa',
    'Por que ninguém fala sobre $tema?',
    'O maior mistério de $tema',
    'Durma ouvindo: $tema',
    'O que aconteceu de verdade com $tema',
  ];
  const paises = ['BR', 'US', 'PT', 'ES', 'MX'];
  const idiomas = ['pt', 'en', 'pt', 'es', 'es'];

  final canais = <Canal>[];
  final todosVideos = <Video>[];

  for (var i = 0; i < nomes.length; i++) {
    // Os 3 primeiros são canais novos, para sempre ter exemplos "explodindo".
    final diasCanal = i < 3 ? 20 + rnd.nextInt(140) : 60 + rnd.nextInt(1200);
    final viewsMes = pow(10, 4 + rnd.nextDouble() * 2.6).toDouble(); // 10 mil a 4 mi
    final views = (viewsMes * diasCanal / 30).round();
    final inscritos = (views / (15 + rnd.nextDouble() * 140)).round();
    final totalVideos = max(3, diasCanal ~/ (3 + rnd.nextInt(10)));
    final p = rnd.nextInt(paises.length);
    final id = 'demo_canal_${tema.hashCode.abs()}_$i';
    final qtdVideos = 1 + rnd.nextInt(4);

    final videos = <Video>[
      for (var j = 0; j < qtdVideos; j++)
        Video(
          id: 'demo_video_${tema.hashCode.abs()}_${i}_$j',
          titulo: titulos[rnd.nextInt(titulos.length)],
          canalId: id,
          canalNome: nomes[i],
          thumbnailUrl: '',
          publicadoEm: DateTime.now().subtract(Duration(days: rnd.nextInt(max(1, dias)))),
          views: (inscritos * (0.3 + rnd.nextDouble() * 25)).round(),
          idioma: idiomas[p],
          inscritosCanal: inscritos,
        ),
    ]..sort((a, b) => b.views.compareTo(a.views));

    todosVideos.addAll(videos);
    canais.add(Canal(
      id: id,
      nome: nomes[i],
      pais: paises[p],
      avatarUrl: '',
      criadoEm: DateTime.now().subtract(Duration(days: diasCanal)),
      inscritos: inscritos,
      views: views,
      totalVideos: totalVideos,
      videos: videos,
    ));
  }

  todosVideos.sort((a, b) => b.views.compareTo(a.views));
  return ResultadoBusca(videos: todosVideos, canais: canais);
}
