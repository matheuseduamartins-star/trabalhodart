import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niche_finder/services/dados_demo.dart';
import 'package:niche_finder/services/dobra_nicho.dart';
import 'package:niche_finder/services/gemini.dart';
import 'package:niche_finder/services/ia_dobra.dart';
import 'package:niche_finder/services/ia_nicho.dart';
import 'package:niche_finder/services/tradutor.dart';
import 'package:niche_finder/services/youtube_service.dart';

void main() {
  setUp(Gemini.esquecerModelo);

  test('escolhe o Flash estável mais novo', () {
    expect(
      Gemini.escolherModelo([
        'gemini-2.0-flash',
        'gemini-2.5-flash',
        'gemini-2.5-flash-lite',
        'gemini-2.5-pro',
        'gemini-3.0-flash-preview',
        'gemini-2.5-flash-image',
        'text-embedding-004',
      ]),
      'gemini-3.0-flash-preview',
    );
    expect(Gemini.escolherModelo(['gemini-2.5-flash-preview-05', 'gemini-2.5-flash']), 'gemini-2.5-flash');
    expect(Gemini.escolherModelo(['gemini-2.5-pro']), Gemini.modeloReserva);
  });

  test('o prompt do estudo leva os dados reais do canal e o gabarito', () {
    final a = analisarCanal(gerarCanalDemo('@romancedeepoca'));
    final p = montarPromptEstudo(a, foco: 'quero shorts');
    expect(p, contains(a.canal.nome));
    expect(p, contains('[OUTLIER]'));
    expect(p, contains(a.outliers.first.titulo));
    expect(p, contains('quero shorts'));
    expect(p, contains('GABARITO'));
    expect(p, contains('25 títulos'));
  });

  test('as 3 etapas: estudo, mercados com títulos reais e seleção', () async {
    final pedidos = <String>[];
    Map<String, dynamic> estudo() => {
          'resumo': 'Romances de época com humilhação e virada.',
          'publico': 'Mulheres 35+',
          'padroes': [
            {'nome': 'Humilhação → virada', 'evidencia': '4 dos 5 outliers', 'porque': 'Catarse'}
          ],
          'anatomia': [
            {
              'titulo': 'Todos RIRAM…',
              'gatilho': 'riso coletivo',
              'conflito': 'salão contra a criada',
              'lacuna': 'quem é ela?',
              'palavrasFortes': ['RIRAM'],
              'porqueFunciona': 'injustiça pública'
            }
          ],
          'candidatas': [
            for (var i = 0; i < 25; i++) {'titulo': 'Ideia $i', 'angulo': 'a', 'baseadoEm': 'b'}
          ],
          'dobras': [
            {'nicho': 'Máfia', 'titulo': 'O capo riu da garçonete…', 'comoAdaptar': 'duque → capo'}
          ],
          'mercados': [
            {'mercado': 'México', 'regiao': 'mx', 'idioma': 'es', 'termoBusca': 'historias de amor'},
            {'mercado': 'Brasil', 'regiao': 'BR', 'idioma': 'pt', 'termoBusca': 'história de amor'},
          ],
          'evitar': ['Títulos curtos'],
        };
    Map<String, dynamic> selecao() => {
          'ideias': [
            {'titulo': 'Ideia fraca', 'angulo': 'a', 'baseadoEm': 'b', 'nota': 4, 'porqueBoa': 'vaga'},
            {'titulo': 'Ideia forte', 'angulo': 'a', 'baseadoEm': 'b', 'nota': 9, 'porqueBoa': 'concreta'},
          ],
          'adaptacoes': [
            {
              'mercado': 'México',
              'idioma': 'es',
              'tituloPt': 'Riram da criada na hacienda…',
              'tituloLocal': 'Se burlaron de la criada…',
              'historiaLocal': 'A briga vira pela herança da hacienda',
              'referencias': ['Hacienda'],
              'baseadoEm': 'La criada que…',
              'porque': 'p',
            }
          ],
        };

    final gemini = MockClient((req) async {
      if (req.method == 'GET') {
        return http.Response(
            jsonEncode({
              'models': [
                {'name': 'models/gemini-2.5-flash', 'supportedGenerationMethods': ['generateContent']}
              ]
            }),
            200);
      }
      final prompt = (jsonDecode(req.body) as Map)['contents'][0]['parts'][0]['text'] as String;
      pedidos.add(prompt);
      final r = prompt.contains('IDEIAS CANDIDATAS') ? selecao() : estudo();
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'pensando…', 'thought': true},
                  {'text': jsonEncode(r)},
                ]
              }
            }
          ]
        })),
        200,
      );
    });

    // YouTube falso: devolve 2 vídeos por país.
    final buscas = <Map<String, String>>[];
    final youtube = YouTubeService('YT', client: MockClient((req) async {
      final q = req.url.queryParameters;
      if (req.url.path.endsWith('/search')) {
        buscas.add(q);
        return http.Response(
            jsonEncode({
              'items': [
                {'id': {'videoId': 'a'}},
                {'id': {'videoId': 'b'}}
              ]
            }),
            200);
      }
      if (req.url.path.endsWith('/videos')) {
        Map<String, dynamic> v(String id, String t, int views) => {
              'id': id,
              'snippet': {'title': t, 'channelId': 'c$id', 'channelTitle': 'C', 'publishedAt': '2026-05-01T00:00:00Z'},
              'statistics': {'viewCount': '$views'},
            };
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'items': [v('a', 'La criada que humillaron', 500000), v('b', 'Otro título', 20000)]
            })),
            200);
      }
      return http.Response(
          jsonEncode({
            'items': [
              for (final id in ['ca', 'cb'])
                {
                  'id': id,
                  'snippet': {'title': 'C', 'publishedAt': '2024-01-01T00:00:00Z'},
                  'statistics': {'subscriberCount': '10000', 'viewCount': '1', 'videoCount': '5'},
                }
            ]
          }),
          200);
    }));

    final tradutor = Tradutor(
        client: MockClient((req) async => http.Response.bytes(
            utf8.encode(jsonEncode([
              [
                ['A criada que humilharam\nOutro título', 'x']
              ],
              null,
              'es'
            ])),
            200)));

    final avisos = <String>[];
    final a = analisarCanal(gerarCanalDemo('@romancedeepoca'));
    final r = await analisarComIA(Gemini('CHAVE', client: gemini), a,
        youtube: youtube, tradutor: tradutor, aviso: avisos.add);

    expect(pedidos, hasLength(2));
    expect(r.candidatas, 25);
    expect(r.anatomia.single.palavrasFortes, ['RIRAM']);
    // Ideias ordenadas pela nota.
    expect(r.ideias.first.titulo, 'Ideia forte');
    expect(r.ideias.first.nota, 9);
    // Busca no país certo, com o termo da IA.
    expect(buscas.first['regionCode'], 'MX');
    expect(buscas.first['q'], 'historias de amor');
    // A seleção recebeu os títulos reais (e traduzidos) do país.
    expect(pedidos.last, contains('La criada que humillaron'));
    expect(pedidos.last, contains('A criada que humilharam'));
    final mx = r.adaptacoes.single;
    expect(mx.historiaLocal, contains('hacienda'));
    expect(mx.dados?.titulosReais.first.titulo, 'La criada que humillaron');
    expect(avisos.any((t) => t.contains('Etapa 2')), isTrue);
  });

  test('sem chave do YouTube, os mercados ficam marcados como sem dados reais', () async {
    final m = MercadoAlvo(mercado: 'EUA', regiao: 'US', idioma: 'en', termoBusca: 'love story');
    await buscarMercados([m], null);
    expect(m.titulosReais, isEmpty);
    expect(m.avisoBusca, contains('modo demo'));
  });

  test('estudo do nicho: o prompt separa canais pequenos dos consolidados', () async {
    final r = gerarDemo('true crime', dias: 30);
    final p = montarPromptNicho(termo: 'true crime', dias: 30, canais: r.canais, videos: r.videos);
    expect(p, contains('CONSOLIDADO'));
    expect(p, contains('Canais pequenos (< 50 mil inscritos)'));
    expect(p, contains(r.canais.first.nome));

    final client = MockClient((req) async => req.method == 'GET'
        ? http.Response(jsonEncode({'models': []}), 200)
        : http.Response.bytes(
            utf8.encode(jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'nota': 12,
                          'veredito': 'talvez',
                          'resumo': 'r',
                          'saturacao': 's',
                          'oportunidades': [],
                          'consolidados': [
                            {'canal': 'Grande', 'motivo': '2 mi de inscritos'}
                          ],
                          'brechas': [],
                          'comoEntrar': ['passo'],
                          'riscos': ['risco'],
                        })
                      }
                    ]
                  }
                }
              ]
            })),
            200));
    final e = await estudarNicho(Gemini('X', client: client),
        termo: 'true crime', dias: 30, canais: r.canais, videos: r.videos);
    expect(e.nota, 10); // limitado a 10
    expect(e.oportunidades, isEmpty);
    expect(e.consolidados.single.canal, 'Grande');
  });

  test('servidor ocupado (503): tenta de novo e depois troca de modelo', () async {
    final chamados = <String>[];
    final avisos = <String>[];
    final client = MockClient((req) async {
      if (req.method == 'GET') {
        return http.Response(
            jsonEncode({
              'models': [
                for (final n in ['gemini-3-flash-preview', 'gemini-2.5-flash', 'gemini-2.5-flash-lite'])
                  {'name': 'models/$n', 'supportedGenerationMethods': ['generateContent']}
              ]
            }),
            200);
      }
      final m = req.url.path.split('/').last.split(':').first;
      chamados.add(m);
      if (m == 'gemini-3-flash-preview') {
        return http.Response(jsonEncode({'error': {'message': 'This model is currently experiencing high demand.'}}), 503);
      }
      return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '{"ok": true}'}
                  ]
                }
              }
            ]
          }),
          200);
    });
    final ia = Gemini('X', client: client, espera: Duration.zero);
    final r = await ia.gerarJson('oi', const {'type': 'OBJECT'}, aviso: avisos.add);
    expect(r['ok'], isTrue);
    expect(chamados, ['gemini-3-flash-preview', 'gemini-3-flash-preview', 'gemini-2.5-flash']);
    expect(await ia.modelo(), 'gemini-2.5-flash');
    expect(avisos, isNotEmpty);

    // Se todos estiverem ocupados, a mensagem explica que é do Google.
    Gemini.esquecerModelo();
    final ocupado = Gemini('X',
        espera: Duration.zero,
        client: MockClient((req) async => req.method == 'GET'
            ? http.Response(jsonEncode({'models': []}), 200)
            : http.Response(jsonEncode({'error': {'message': 'high demand'}}), 503)));
    await expectLater(
      ocupado.gerarJson('oi', const {'type': 'OBJECT'}),
      throwsA(isA<ErroIA>().having((e) => e.mensagem, 'mensagem', contains('sobrecarregados'))),
    );
  });

  test('erros viram mensagens em português', () async {
    Gemini com(int status, String msg) => Gemini('X',
        client: MockClient((req) async => req.method == 'GET'
            ? http.Response(jsonEncode({'models': []}), 200)
            : http.Response(jsonEncode({'error': {'message': msg}}), status)));

    final a = analisarCanal(gerarCanalDemo('@egito'));
    await expectLater(
      analisarComIA(com(429, 'Resource has been exhausted (e.g. check quota).'), a),
      throwsA(isA<ErroIA>().having((e) => e.mensagem, 'mensagem', contains('Limite grátis'))),
    );
    Gemini.esquecerModelo();
    await expectLater(
      analisarComIA(com(400, 'API key not valid. Please pass a valid API key.'), a),
      throwsA(isA<ErroIA>().having((e) => e.mensagem, 'mensagem', contains('chave do Gemini'))),
    );
  });
}
