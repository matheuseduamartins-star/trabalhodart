import 'dart:convert';

import 'package:http/http.dart' as http;

/// Erro da IA com uma mensagem em português para mostrar na tela.
class ErroIA implements Exception {
  ErroIA(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

/// Cliente simples da API do Google Gemini (chave grátis em aistudio.google.com).
class Gemini {
  Gemini(this.chave, {http.Client? client, this.espera = const Duration(seconds: 3)})
      : _client = client ?? http.Client();

  final String chave;
  final http.Client _client;

  /// Quanto esperar antes de tentar de novo o mesmo modelo (0 nos testes).
  final Duration espera;

  static const _host = 'generativelanguage.googleapis.com';
  static const modeloReserva = 'gemini-flash-latest';

  /// Modelos que a chave pode usar, em ordem de preferência (guardado enquanto o app estiver aberto).
  static List<String>? _fila;

  /// Último modelo que respondeu (é o primeiro a ser tentado na próxima vez).
  static String? _modeloUsado;

  /// Só para os testes.
  static void esquecerModelo() {
    _fila = null;
    _modeloUsado = null;
  }

  Map<String, String> get _cabecalhos => {
        'x-goog-api-key': chave,
        'Content-Type': 'application/json',
      };

  /// Modelo que respondeu por último (ou o preferido, se nenhum respondeu ainda).
  Future<String> modelo() async => _modeloUsado ?? (await _modelos()).first;

  /// Lista os modelos "Flash" que a chave pode usar (rápidos e com plano grátis).
  /// O Google lança modelos novos com frequência; assim o app não fica preso a um nome antigo.
  Future<List<String>> _modelos() async {
    if (_fila != null) return _fila!;
    try {
      final resp = await _client.get(
        Uri.https(_host, '/v1beta/models', {'pageSize': '200'}),
        headers: _cabecalhos,
      );
      if (resp.statusCode != 200) _erroHttp(resp.statusCode, _detalhe(resp));
      final lista = (jsonDecode(utf8.decode(resp.bodyBytes))['models'] as List?) ?? [];
      _fila = escolherModelos([
        for (final m in lista)
          if (((m['supportedGenerationMethods'] as List?) ?? []).contains('generateContent'))
            (m['name'] as String).replaceFirst('models/', ''),
      ]);
    } on ErroIA {
      rethrow;
    } catch (_) {
      _fila = [modeloReserva];
    }
    return _fila!;
  }

  /// O modelo preferido entre [nomes].
  static String escolherModelo(List<String> nomes) => escolherModelos(nomes).first;

  /// Ordem de tentativa: os 2 Flash mais novos, depois um Flash-Lite (mais leve, quase
  /// nunca fica sobrecarregado) e por fim o apelido "gemini-flash-latest".
  /// Cada modelo tem a sua própria fila e o seu próprio limite grátis no Google,
  /// então trocar de modelo costuma resolver o erro "high demand".
  static List<String> escolherModelos(List<String> nomes) {
    const fora = ['image', 'tts', 'audio', 'live', 'embedding', 'exp', 'thinking', 'learnlm', '8b'];
    final validos = nomes.where((n) {
      final x = n.toLowerCase();
      return x.startsWith('gemini-') && x.contains('flash') && !fora.any(x.contains);
    }).toList();

    double versao(String n) => double.tryParse(RegExp(r'gemini-(\d+(\.\d+)?)').firstMatch(n)?.group(1) ?? '') ?? 0;
    int nota(String n) {
      var p = 0;
      if (!n.contains('preview')) p += 2; // estável primeiro
      if (!RegExp(r'-\d{3}$').hasMatch(n)) p += 1; // sem número de revisão no fim
      return p;
    }

    int ordem(String a, String b) {
      final v = versao(b).compareTo(versao(a));
      return v != 0 ? v : nota(b).compareTo(nota(a));
    }

    final flash = validos.where((n) => !n.contains('lite')).toList()..sort(ordem);
    final lite = validos.where((n) => n.contains('lite')).toList()..sort(ordem);
    // Se a versão mais nova só existe em "preview", tudo bem usar.
    return {...flash.take(2), ...lite.take(1), modeloReserva}.toList();
  }

  /// Manda [prompt] e devolve a resposta já como JSON, seguindo [esquema].
  /// Se o modelo estiver sobrecarregado (503) ou sem cota (429), espera e tenta
  /// de novo; depois tenta o próximo modelo da fila. [aviso] mostra o progresso na tela.
  Future<Map<String, dynamic>> gerarJson(
    String prompt,
    Map<String, dynamic> esquema, {
    double temperatura = 0.9,
    void Function(String)? aviso,
  }) async {
    final fila = [...await _modelos()];
    if (_modeloUsado != null && fila.remove(_modeloUsado)) fila.insert(0, _modeloUsado!);

    final corpo = jsonEncode({
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': prompt}
          ],
        }
      ],
      'generationConfig': {
        'temperature': temperatura,
        'responseMimeType': 'application/json',
        'responseSchema': esquema,
      },
    });

    var ultimoStatus = 0;
    var ultimoDetalhe = '';
    for (var i = 0; i < fila.length; i++) {
      final m = fila[i];
      for (var tentativa = 0; tentativa < 2; tentativa++) {
        final resp = await _client.post(
          Uri.https(_host, '/v1beta/models/$m:generateContent'),
          headers: _cabecalhos,
          body: corpo,
        );
        if (resp.statusCode == 200) {
          _modeloUsado = m;
          return _lerResposta(resp);
        }
        ultimoStatus = resp.statusCode;
        ultimoDetalhe = _detalhe(resp);

        final ocupado = const [500, 502, 503, 504].contains(resp.statusCode);
        final semCota = resp.statusCode == 429;
        final naoExiste = resp.statusCode == 404;
        if (!ocupado && !semCota && !naoExiste) _erroHttp(resp.statusCode, ultimoDetalhe);

        // Servidor ocupado: espera um pouco e tenta o mesmo modelo mais uma vez.
        if (ocupado && tentativa == 0) {
          aviso?.call('Os servidores do Gemini estão ocupados. Tentando de novo…');
          await Future.delayed(espera);
          continue;
        }
        break; // vai para o próximo modelo
      }
      if (i + 1 < fila.length) {
        aviso?.call('O modelo $m não respondeu agora. Tentando com ${fila[i + 1]}…');
      }
    }
    _erroHttp(ultimoStatus, ultimoDetalhe);
  }

  Map<String, dynamic> _lerResposta(http.Response resp) {
    final json = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final candidatos = (json['candidates'] as List?) ?? [];
    if (candidatos.isEmpty) {
      final motivo = json['promptFeedback']?['blockReason'];
      throw ErroIA('A IA não respondeu${motivo == null ? '' : ' (bloqueado: $motivo)'}. Tente de novo.');
    }
    final partes = (candidatos.first['content']?['parts'] as List?) ?? [];
    final texto = partes
        .where((p) => p['thought'] != true)
        .map((p) => p['text'] as String? ?? '')
        .join()
        .trim();
    try {
      return jsonDecode(texto) as Map<String, dynamic>;
    } catch (_) {
      throw ErroIA('A IA devolveu uma resposta incompleta. Clique em "Gerar de novo".');
    }
  }

  static String _detalhe(http.Response resp) {
    try {
      return (jsonDecode(utf8.decode(resp.bodyBytes))['error']?['message'] as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Never _erroHttp(int status, String detalhe) {
    final d = detalhe.toLowerCase();
    if (const [500, 502, 503, 504].contains(status)) {
      throw ErroIA('Os servidores do Gemini estão sobrecarregados agora (isso é do Google, não do app). '
          'Espere alguns minutos e clique em "Gerar de novo".');
    }
    if (status == 429 || d.contains('quota')) {
      throw ErroIA('Limite grátis do Gemini atingido por agora. Espere um minuto (ou até amanhã, '
          'se for o limite diário) e tente de novo.');
    }
    if (d.contains('api key') || d.contains('api_key') || status == 401 || status == 403) {
      throw ErroIA('A chave do Gemini não foi aceita. Confira se copiou a chave inteira do AI Studio.');
    }
    if (d.contains('location') || d.contains('region')) {
      throw ErroIA('O Gemini não está disponível nesta região para essa chave.');
    }
    throw ErroIA('A IA respondeu com erro $status${detalhe.isEmpty ? '' : ': $detalhe'}');
  }
}
