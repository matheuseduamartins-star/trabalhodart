import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niche_finder/models.dart';
import 'package:niche_finder/services/dobra_nicho.dart';
import 'package:niche_finder/services/gemini.dart';
import 'package:niche_finder/services/ia_canal_novo.dart';
import 'package:niche_finder/services/youtube_service.dart';

Video _v(String id, String canal, int views, int inscritos) => Video(
      id: id,
      titulo: 'Título $id',
      canalId: canal,
      canalNome: 'Canal $canal',
      thumbnailUrl: '',
      publicadoEm: DateTime(2026, 5, 1),
      views: views,
      inscritosCanal: inscritos,
    );

http.Response _resposta(Map<String, dynamic> obj) => http.Response.bytes(
      utf8.encode(jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': jsonEncode(obj)}
              ]
            }
          }
        ]
      })),
      200,
    );

void main() {
  setUp(Gemini.esquecerModelo);

  test('demo com "novo" gera um canal sem vídeos e com descrição', () {
    final d = gerarCanalDemo('@meucanalnovo');
    expect(d.videos, isEmpty);
    expect(d.canal.descricao, isNotEmpty);
  });

  test('referências: os que mais superaram o canal, no máximo 3 por concorrente', () {
    final refs = referenciasDoNicho([
      for (var i = 0; i < 6; i++) _v('a$i', 'A', 900000, 1000), // canal A domina
      _v('b1', 'B', 50000, 1000),
      _v('c1', 'C', 3000, 100), // poucas views: fica de fora
    ]);
    expect(refs.where((v) => v.canalId == 'A'), hasLength(3));
    expect(refs.map((v) => v.id), contains('b1'));
    expect(refs.map((v) => v.id), isNot(contains('c1')));
  });

  test('prompt do perfil usa nome, descrição e o que o dono contou', () {
    final c = gerarCanalDemo('@meucanalnovo').canal;
    final p = montarPromptPerfil(c, descricaoUsuario: 'traição em casamentos');
    expect(p, contains(c.nome));
    expect(p, contains(c.descricao));
    expect(p, contains('traição em casamentos'));
  });

  test('canal novo: perfil → concorrentes (demo) → estudo → seleção', () async {
    final pedidos = <String>[];
    final client = MockClient((req) async {
      if (req.method == 'GET') return http.Response(jsonEncode({'models': []}), 200);
      final prompt = (jsonDecode(req.body) as Map)['contents'][0]['parts'][0]['text'] as String;
      pedidos.add(prompt);
      if (prompt.contains('O DONO DO CANAL DIZ') || prompt.contains('NOME DO CANAL')) {
        return _resposta({
          'nicho': 'histórias narradas de traição em casamentos',
          'publico': 'mulheres 30+',
          'idioma': 'pt',
          'regiao': 'BR',
          'termos': ['histórias de traição', 'casamento drama'],
        });
      }
      if (prompt.contains('IDEIAS CANDIDATAS')) {
        return _resposta({
          'ideias': [
            {'titulo': 'Ideia boa', 'angulo': 'a', 'baseadoEm': 'b', 'nota': 8, 'porqueBoa': 'concreta'}
          ],
          'adaptacoes': [],
        });
      }
      return _resposta({
        'resumo': 'r',
        'publico': 'p',
        'padroes': [],
        'anatomia': [],
        'concorrentes': [
          {'canal': 'Noites de histórias de traição', 'motivo': 'm', 'oQueCopiar': 'o'}
        ],
        'candidatas': [
          for (var i = 0; i < 25; i++) {'titulo': 'Ideia $i', 'angulo': 'a', 'baseadoEm': 'b'}
        ],
        'dobras': [],
        'mercados': [],
        'evitar': [],
      });
    });

    final avisos = <String>[];
    final canal = gerarCanalDemo('@meucanalnovo').canal;
    final r = await analisarCanalNovo(Gemini('X', client: client), canal,
        foco: 'traição', youtube: null, aviso: avisos.add);

    expect(pedidos, hasLength(3)); // perfil, estudo, seleção
    expect(pedidos[1], contains('CANAL NOVO (ainda sem vídeos)'));
    expect(pedidos[1], contains('VÍDEOS DOS CONCORRENTES'));
    expect(r.canalNovo, isTrue);
    expect(r.nicho, contains('traição'));
    expect(r.termos, ['histórias de traição', 'casamento drama']);
    expect(r.referencias, isNotEmpty);
    // O concorrente citado pela IA foi ligado ao canal real da busca.
    expect(r.concorrentes.single.canal, isNotNull);
    expect(r.ideias.single.nota, 8);
    expect(avisos.any((t) => t.contains('Etapa 2 de 5')), isTrue);
  });
  test('canal sem playlist de uploads (nunca postou) volta sem vídeos, sem erro', () async {
    for (final contagem in ['0', '3']) {
      final yt = YouTubeService('YT', client: MockClient((req) async {
        if (req.url.path.endsWith('/channels')) {
          return http.Response.bytes(
              utf8.encode(jsonEncode({
                'items': [
                  {
                    'id': 'UC1234567890123456789012',
                    'snippet': {'title': 'Meu Canal', 'description': 'traições', 'publishedAt': '2026-11-01T00:00:00Z'},
                    'statistics': {'subscriberCount': '2', 'viewCount': '0', 'videoCount': contagem},
                    'contentDetails': {
                      'relatedPlaylists': {'uploads': 'UU1234567890123456789012'}
                    },
                    'brandingSettings': {
                      'channel': {'keywords': 'drama casamento'}
                    },
                  }
                ]
              })),
              200);
        }
        // O YouTube responde 404 quando a playlist "uploads" ainda não existe.
        return http.Response(
            jsonEncode({
              'error': {
                'code': 404,
                'message': "The playlist identified with the request's <code>playlistId</code> parameter cannot be found."
              }
            }),
            404);
      }));
      final d = await yt.buscarCanal('@meucanal');
      expect(d.videos, isEmpty);
      expect(d.canal.descricao, contains('traições'));
      expect(d.canal.descricao, contains('drama casamento'));
    }
  });
}
