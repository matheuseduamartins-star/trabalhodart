import 'dart:math';

import 'analise.dart';

/// As 4 abas do Niche Finder.
enum Categoria { explodindo, subindoRapido, altaTracao, potencialForte }

/// Um vídeo encontrado na busca.
class Video {
  Video({
    required this.id,
    required this.titulo,
    required this.canalId,
    required this.canalNome,
    required this.thumbnailUrl,
    required this.publicadoEm,
    required this.views,
    this.idioma = '',
    this.inscritosCanal = 0,
    this.duracaoSegundos = 0,
    String? tituloOriginal,
  }) : tituloOriginal = tituloOriginal ?? titulo;

  /// Duração do vídeo (0 = desconhecida).
  final int duracaoSegundos;

  /// Título no idioma do canal (igual a [titulo] quando não foi traduzido).
  final String tituloOriginal;
  bool get foiTraduzido => tituloOriginal != titulo;

  /// Cópia do vídeo com o título traduzido.
  Video comTitulo(String novo) => Video(
        id: id,
        titulo: novo,
        canalId: canalId,
        canalNome: canalNome,
        thumbnailUrl: thumbnailUrl,
        publicadoEm: publicadoEm,
        views: views,
        idioma: idioma,
        inscritosCanal: inscritosCanal,
        duracaoSegundos: duracaoSegundos,
        tituloOriginal: tituloOriginal,
      );

  final String id;
  final String titulo;
  final String canalId;
  final String canalNome;
  final String thumbnailUrl;
  final DateTime publicadoEm;
  final int views;
  final String idioma;

  /// Preenchido depois, quando buscamos os dados do canal.
  int inscritosCanal;

  /// Quantas vezes o vídeo teve mais views do que o canal tem inscritos.
  /// Ex.: canal com 10 mil inscritos e vídeo com 200 mil views = 20x.
  double get multiplicador => views / max(100, inscritosCanal);

  /// Nota de 1 a 99 de "o quanto o vídeo estourou".
  int get scoreViral => calcularScoreViral(multiplicador);

  bool get ehDemo => id.startsWith('demo');
  /// Link direto do vídeo e do canal (pelo ID que veio da API).
  String get url => 'https://www.youtube.com/watch?v=$id';
  String get canalUrl => 'https://www.youtube.com/channel/$canalId';
}

/// Um canal encontrado na busca.
class Canal {
  Canal({
    required this.id,
    required this.nome,
    required this.pais,
    required this.avatarUrl,
    required this.criadoEm,
    required this.inscritos,
    required this.views,
    required this.totalVideos,
    required this.videos,
    this.descricao = '',
  });

  final String id;
  final String nome;

  /// Descrição + palavras-chave do canal (usadas quando o canal ainda não tem vídeos).
  final String descricao;
  final String pais;
  final String avatarUrl;
  final DateTime criadoEm;
  final int inscritos;
  final int views;
  final int totalVideos;

  /// Vídeos deste canal que apareceram na busca (mais vistos primeiro).
  final List<Video> videos;

  int get diasDeCanal => max(1, DateTime.now().difference(criadoEm).inDays);
  double get viewsPorMes => views / max(1.0, diasDeCanal / 30.0);
  double get viewsPorVideo => totalVideos == 0 ? 0 : views / totalVideos;

  /// Em qual aba o canal aparece (null = não é uma oportunidade).
  late final Categoria? categoria = classificarCanal(this);

  bool get ehDemo => id.startsWith('demo');
  /// Link direto da página do canal (pelo ID que veio da API).
  String get url => 'https://www.youtube.com/channel/$id';
}

/// Um canal e os últimos vídeos dele (usado na Dobra de Nicho).
class CanalComVideos {
  CanalComVideos({required this.canal, required this.videos});
  final Canal canal;
  final List<Video> videos;
}

class ResultadoBusca {
  ResultadoBusca({required this.videos, required this.canais});
  final List<Video> videos;
  final List<Canal> canais;
}
