import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

/// Tradução grátis usando o endereço público do Google Tradutor (client=gtx).
/// Não precisa de chave, mas não é uma API oficial: pode mudar ou parar um dia.
/// Se falhar, o app continua com os títulos originais.
class Tradutor {
  Tradutor({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  /// Traduz vários textos para [destino]. Devolve as traduções (mesma ordem)
  /// e o idioma detectado (ex.: "ru").
  Future<({List<String> textos, String idioma})> traduzir(List<String> textos, {String destino = 'pt'}) async {
    final saida = <String>[];
    var idioma = '';
    // Manda em lotes: um texto por linha.
    for (var i = 0; i < textos.length; i += 25) {
      final lote = textos.sublist(i, i + 25 > textos.length ? textos.length : i + 25);
      final limpos = lote.map((t) => t.replaceAll('\n', ' ')).toList();
      final resp = await _client.post(
        Uri.https('translate.googleapis.com', '/translate_a/single',
            {'client': 'gtx', 'sl': 'auto', 'tl': destino, 'dt': 't'}),
        body: {'q': limpos.join('\n')},
      );
      if (resp.statusCode != 200) throw Exception('Tradutor respondeu ${resp.statusCode}');
      final json = jsonDecode(utf8.decode(resp.bodyBytes)) as List;
      final partes = (json[0] as List).map((p) => (p as List)[0] as String? ?? '').join();
      if (idioma.isEmpty && json.length > 2 && json[2] is String) idioma = json[2] as String;
      final linhas = partes.split('\n').map((l) => l.trim()).toList();
      // Se o número de linhas não bater, fica com o original deste lote.
      saida.addAll(linhas.length == lote.length ? linhas : lote);
    }
    return (textos: saida, idioma: idioma);
  }
}

const nomesIdiomas = {
  'pt': 'português', 'en': 'inglês', 'es': 'espanhol', 'ru': 'russo', 'uk': 'ucraniano',
  'de': 'alemão', 'fr': 'francês', 'it': 'italiano', 'ja': 'japonês', 'ko': 'coreano',
  'zh-CN': 'chinês', 'zh-TW': 'chinês', 'hi': 'hindi', 'ar': 'árabe', 'tr': 'turco', 'pl': 'polonês',
  'id': 'indonésio', 'vi': 'vietnamita', 'th': 'tailandês', 'nl': 'holandês',
};

String nomeIdioma(String codigo) => nomesIdiomas[codigo] ?? codigo;

/// Resultado de preparar os vídeos de um canal para a análise em português.
class TraducaoCanal {
  TraducaoCanal({required this.dados, required this.idioma, this.aviso});
  final CanalComVideos dados;
  final String idioma; // idioma original detectado ('' = não sei)
  final String? aviso; // mensagem se a tradução falhou
  bool get traduzido => idioma.isNotEmpty && idioma != 'pt';
}

/// Traduz os títulos do canal para português (se não estiverem em português).
Future<TraducaoCanal> traduzirCanal(CanalComVideos dados, {Tradutor? tradutor}) async {
  if (dados.videos.isEmpty) return TraducaoCanal(dados: dados, idioma: '');
  try {
    final r = await (tradutor ?? Tradutor()).traduzir([for (final v in dados.videos) v.titulo]);
    if (r.idioma == 'pt') return TraducaoCanal(dados: dados, idioma: 'pt');
    final videos = [
      for (var i = 0; i < dados.videos.length; i++) dados.videos[i].comTitulo(r.textos[i]),
    ];
    return TraducaoCanal(
      dados: CanalComVideos(canal: dados.canal, videos: videos),
      idioma: r.idioma,
    );
  } catch (_) {
    return TraducaoCanal(
      dados: dados,
      idioma: '',
      aviso: 'Não foi possível traduzir os títulos agora; a análise usa os títulos originais.',
    );
  }
}
