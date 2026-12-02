import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models.dart';
import 'dobra_nicho.dart';

class YouTubeException implements Exception {
  YouTubeException(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

/// Conversa com a YouTube Data API v3.
///
/// Custo de cota por busca: search = 100 unidades, videos e channels = 1 cada.
/// A cota grátis é de 10.000 unidades por dia (~95 buscas).
class YouTubeService {
  YouTubeService(this.apiKey, {http.Client? client}) : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;

  Future<Map<String, dynamic>> _get(String recurso, Map<String, String> params) async {
    final uri = Uri.https('www.googleapis.com', '/youtube/v3/$recurso', {...params, 'key': apiKey});
    final resp = await _client.get(uri);
    final dados = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    if (resp.statusCode != 200) {
      final erro = dados['error'];
      final msg = erro is Map ? erro['message'] : 'Erro ${resp.statusCode}';
      throw YouTubeException('YouTube API: $msg');
    }
    return dados;
  }

  /// Busca os vídeos mais vistos de um tema nos últimos [dias] dias e
  /// os dados dos canais que publicaram esses vídeos.
  Future<ResultadoBusca> buscar({
    required String termo,
    int dias = 7,
    String? idioma,
    String? regiao,
    int maxResultados = 50,
  }) async {
    final desde = DateTime.now().toUtc().subtract(Duration(days: dias));

    // 1) Procura os vídeos.
    final busca = await _get('search', {
      'part': 'snippet',
      'type': 'video',
      'q': termo,
      'order': 'viewCount',
      'publishedAfter': _rfc3339(desde),
      'maxResults': '$maxResultados',
      if (idioma != null) 'relevanceLanguage': idioma,
      if (regiao != null) 'regionCode': regiao,
    });
    final ids = <String>[];
    for (final item in (busca['items'] as List?) ?? []) {
      final id = (item as Map)['id'];
      if (id is Map && id['videoId'] is String) ids.add(id['videoId'] as String);
    }
    if (ids.isEmpty) return ResultadoBusca(videos: [], canais: []);

    // 2) Pega as estatísticas (views) dos vídeos.
    final dadosVideos = await _get('videos', {'part': 'snippet,statistics', 'id': ids.join(',')});
    final videos = [
      for (final v in (dadosVideos['items'] as List?) ?? []) _videoDeJson(v as Map<String, dynamic>),
    ];

    // 3) Pega os dados dos canais (de 50 em 50, limite da API).
    final canalIds = videos.map((v) => v.canalId).toSet().toList();
    final canais = <Canal>[];
    for (var i = 0; i < canalIds.length; i += 50) {
      final lote = canalIds.sublist(i, min(i + 50, canalIds.length));
      final resp = await _get('channels', {'part': 'snippet,statistics', 'id': lote.join(',')});
      for (final c in (resp['items'] as List?) ?? []) {
        canais.add(_canalDeJson(c as Map<String, dynamic>, videos));
      }
    }

    final inscritos = {for (final c in canais) c.id: c.inscritos};
    for (final v in videos) {
      v.inscritosCanal = inscritos[v.canalId] ?? 0;
    }
    videos.sort((a, b) => b.views.compareTo(a.views));
    return ResultadoBusca(videos: videos, canais: canais);
  }

  Video _videoDeJson(Map<String, dynamic> json) {
    final snippet = json['snippet'] as Map<String, dynamic>;
    final stats = (json['statistics'] as Map?) ?? {};
    return Video(
      id: json['id'] as String,
      titulo: snippet['title'] as String? ?? '',
      canalId: snippet['channelId'] as String? ?? '',
      canalNome: snippet['channelTitle'] as String? ?? '',
      thumbnailUrl: _thumb(snippet),
      publicadoEm: DateTime.tryParse('${snippet['publishedAt']}') ?? DateTime.now(),
      views: _int(stats['viewCount']),
      idioma: (snippet['defaultAudioLanguage'] ?? snippet['defaultLanguage'] ?? '') as String,
      duracaoSegundos: duracaoIso((json['contentDetails'] as Map?)?['duration'] as String?),
    );
  }

  /// Lê um canal a partir do link, @handle ou ID, junto com os últimos vídeos dele.
  /// Custa ~3 unidades de cota (ou ~103 se for preciso procurar o canal pelo nome).
  Future<CanalComVideos> buscarCanal(String entrada, {int maxVideos = 50}) async {
    final ref = interpretarEntradaCanal(entrada);
    if (ref.vazio) throw YouTubeException('Cole o link de um canal, um @handle ou o ID.');

    var id = ref.id;
    if (id == null && ref.busca != null) {
      // Link antigo (/c/nome ou /user/nome) ou só um nome: procura o canal.
      final r = await _get('search', {'part': 'snippet', 'type': 'channel', 'q': ref.busca!, 'maxResults': '1'});
      final itens = (r['items'] as List?) ?? [];
      if (itens.isEmpty) throw YouTubeException('Nenhum canal encontrado para "${ref.busca}".');
      id = ((itens.first as Map)['id'] as Map)['channelId'] as String;
    }

    final dados = await _get('channels', {
      'part': 'snippet,statistics,contentDetails,brandingSettings',
      if (id != null) 'id': id else 'forHandle': ref.handle!,
    });
    final itens = (dados['items'] as List?) ?? [];
    if (itens.isEmpty) throw YouTubeException('Canal não encontrado. Confira o link.');
    final json = itens.first as Map<String, dynamic>;

    // Todo canal tem uma playlist "uploads" com todos os vídeos, do mais novo ao mais antigo.
    final uploads = (((json['contentDetails'] as Map?)?['relatedPlaylists'] as Map?)?['uploads']) as String?;
    var videos = <Video>[];
    // Canal sem nenhum vídeo: o YouTube nem cria a playlist "uploads" (pedir dá erro 404).
    final totalVideos = int.tryParse('${((json['statistics'] as Map?) ?? {})['videoCount'] ?? ''}');
    if (uploads != null && totalVideos != 0) {
      Map<String, dynamic> lista;
      try {
        lista = await _get('playlistItems', {
          'part': 'contentDetails',
          'playlistId': uploads,
          'maxResults': '$maxVideos',
        });
      } on YouTubeException catch (e) {
        if (!e.mensagem.toLowerCase().contains('playlist')) rethrow;
        lista = const {}; // playlist ainda não existe = canal sem vídeos
      }
      final ids = [
        for (final item in (lista['items'] as List?) ?? [])
          ((item as Map)['contentDetails'] as Map)['videoId'] as String,
      ];
      if (ids.isNotEmpty) {
        final dv = await _get('videos', {'part': 'snippet,statistics,contentDetails', 'id': ids.join(',')});
        videos = [for (final v in (dv['items'] as List?) ?? []) _videoDeJson(v as Map<String, dynamic>)];
      }
    }

    final canal = _canalDeJson(json, videos);
    for (final v in videos) {
      v.inscritosCanal = canal.inscritos;
    }
    return CanalComVideos(canal: canal, videos: videos);
  }

  Canal _canalDeJson(Map<String, dynamic> json, List<Video> todosVideos) {
    final id = json['id'] as String;
    final snippet = json['snippet'] as Map<String, dynamic>;
    final stats = (json['statistics'] as Map?) ?? {};
    final palavras = ((json['brandingSettings'] as Map?)?['channel'] as Map?)?['keywords'] as String? ?? '';
    final descricao = [
      snippet['description'] as String? ?? '',
      if (palavras.isNotEmpty) 'Palavras-chave: $palavras',
    ].where((t) => t.trim().isNotEmpty).join('\n');
    return Canal(
      id: id,
      descricao: descricao,
      nome: snippet['title'] as String? ?? '',
      pais: snippet['country'] as String? ?? '',
      avatarUrl: _thumb(snippet),
      criadoEm: DateTime.tryParse('${snippet['publishedAt']}') ?? DateTime.now(),
      inscritos: _int(stats['subscriberCount']), // 0 se o canal esconde
      views: _int(stats['viewCount']),
      totalVideos: _int(stats['videoCount']),
      videos: todosVideos.where((v) => v.canalId == id).toList()
        ..sort((a, b) => b.views.compareTo(a.views)),
    );
  }

  static int _int(dynamic v) => int.tryParse('${v ?? 0}') ?? 0;

  static String _thumb(Map<String, dynamic> snippet) {
    final t = snippet['thumbnails'];
    if (t is! Map) return '';
    for (final k in ['medium', 'high', 'default']) {
      final m = t[k];
      if (m is Map && m['url'] is String) return m['url'] as String;
    }
    return '';
  }

  /// Formato de data que a API exige: 2026-11-17T12:00:00Z
  static String _rfc3339(DateTime utc) => '${utc.toIso8601String().split('.').first}Z';
}
