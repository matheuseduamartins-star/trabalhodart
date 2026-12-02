import 'package:flutter_test/flutter_test.dart';
import 'package:niche_finder/models.dart';
import 'package:niche_finder/services/dobra_nicho.dart';

void main() {
  group('interpretarEntradaCanal', () {
    test('link com @handle', () {
      expect(interpretarEntradaCanal('https://www.youtube.com/@MeuCanal/videos').handle, '@MeuCanal');
    });
    test('link com /channel/ID', () {
      expect(interpretarEntradaCanal('youtube.com/channel/UC1234567890123456789012').id,
          'UC1234567890123456789012');
    });
    test('só o ID', () {
      expect(interpretarEntradaCanal('UC1234567890123456789012').id, 'UC1234567890123456789012');
    });
    test('só o @handle', () {
      expect(interpretarEntradaCanal('@outro').handle, '@outro');
    });
    test('nome solto vira busca', () {
      expect(interpretarEntradaCanal('Mistérios do Egito').busca, 'Mistérios do Egito');
    });
  });

  test('duração ISO 8601', () {
    expect(duracaoIso('PT1H2M3S'), 3723);
    expect(duracaoIso('PT15M'), 900);
    expect(duracaoIso(null), 0);
  });

  test('análise do canal demo encontra os temas que estouram', () {
    final a = analisarCanal(gerarCanalDemo('@egito'));
    expect(a.outliers, isNotEmpty);
    // No demo, "maldição" e "múmias" foram feitos para performar melhor.
    final top3 = a.temasFortes.take(3).map((t) => t.chave).toList();
    expect(top3, anyOf(contains('maldição'), contains('múmias'), contains('faraó')));
    expect(a.formatos, isNotEmpty);
    expect(a.formatos.every((f) => f.modelo.contains('[TEMA]')), isTrue);
    // As ideias são títulos prontos, sem [TEMA] sobrando.
    expect(a.ideias, isNotEmpty);
    expect(a.ideias.any((i) => i.titulo.contains('[TEMA]')), isFalse);
    expect(a.dobras, isNotEmpty);
    // Canal em português: não sugere adaptar para o Brasil.
    expect(a.adaptacoes.any((x) => x.mercado == 'Brasil'), isFalse);
  });

  test('canal de romance narrado: ganchos, elementos certos e dobras com sentido', () {
    Video v(String t, int views, int i) => Video(
          id: 'r$i',
          titulo: t,
          canalId: 'c',
          canalNome: 'c',
          thumbnailUrl: '',
          publicadoEm: DateTime(2026, 1, i + 1),
          views: views,
        );
    // Títulos parecidos com os do canal analisado (já traduzidos).
    final videos = [
      v('Eles se casaram contra a vontade, sem sequer se verem... Mas no dia do seu CASAMENTO, uma SURPRESA INESPERADA a aguardava...', 22000000, 0),
      v('"Sou muito velho para você?" - perguntou a duquesa... Mas o cavaleiro respondeu sem hesitar!', 1100000, 1),
      v('Todos RIRAM quando o príncipe estendeu a mão para mim... Mas assim que ouviram meu NOME, todo o salão congelou!', 890000, 2),
      v('O garanhão indomável SE AJOELHOU na frente de um plebeu – e o duque decidiu descobrir quem ela era', 860000, 3),
      v('MEU MARIDO ME DEIXOU NO BAILE - SEU RIVAL DISSE: "DANÇA COMIGO"', 620000, 4),
      v('A duquesa humilhou a criada no baile... Mas o duque viu tudo', 100000, 5),
      v('O cavaleiro voltou da guerra e encontrou a duquesa sozinha no castelo', 90000, 6),
      v('Uma SURPRESA INESPERADA no casamento do duque', 95000, 7),
      v('O príncipe e a plebeia: o casamento que ninguém aceitou', 80000, 8),
      v('O duque escolheu a criada no baile de inverno', 85000, 9),
    ];
    final canal = Canal(
      id: 'c', nome: 'c', pais: 'RU', avatarUrl: '', criadoEm: DateTime(2024),
      inscritos: 100000, views: 30000000, totalVideos: 10, videos: videos,
    );
    final a = analisarCanal(CanalComVideos(canal: canal, videos: videos), idiomaOriginal: 'ru');

    expect(a.narrativo, isTrue);
    final chaves = a.temasFortes.map((t) => t.chave).toList() + a.temasFracos.map((t) => t.chave).toList();
    // Lixo que aparecia antes não pode virar tema.
    for (final lixo in ['sou', 'perguntou', 'respondeu', 'surpresa', 'inesperada']) {
      expect(chaves, isNot(contains(lixo)), reason: '"$lixo" não deveria ser tema');
    }
    // "surpresa inesperada" aparece em 2 vídeos, mas só um estourou (22 mi): não pode
    // virar um tema "gigante" por causa de um único vídeo viral.
    expect(a.temasFortes.every((t) => t.vezesMediana < 20), isTrue);
    expect(chaves, contains('duque'));

    // Pessoa nunca vira lugar ("o baile decidiu descobrir…").
    expect(a.ideias.any((i) => i.titulo.contains('o baile decidiu')), isFalse);
    expect(a.ideias.where((i) => !i.titulo.endsWith('Parte 2')), isNotEmpty);

    // Ganchos não usam [TEMA]; mantêm o título inteiro.
    expect(a.formatos.any((f) => f.modelo.contains('[TEMA]')), isFalse);
    expect(a.formatos.first.estrutura, contains('Reviravolta ("Mas…", "Até que…")'));

    // Dobras trocam personagens (não aparece Chernobyl nem Mitologia).
    expect(a.dobras.map((d) => d.nicho), contains('Romance moderno (CEO)'));
    final ceo = a.dobras.firstWhere((d) => d.nicho == 'Romance moderno (CEO)');
    expect(ceo.trocas, isNotEmpty);
    expect(a.dobras.any((d) => d.titulo.contains('Chernobyl')), isFalse);

    // Adaptação sem "uma a Mula sem Cabeça": no modo narrativo troca o cenário.
    final brasil = a.adaptacoes.firstWhere((x) => x.mercado == 'Brasil');
    expect(brasil.titulos.first, isNot(contains('Mula')));
  });

  test('canal russo (títulos traduzidos) acha nomes próprios e sugere o Brasil', () {
    Video v(String t, int views, int i) => Video(
          id: 'x$i',
          titulo: t,
          tituloOriginal: 'русский $i',
          canalId: 'c',
          canalNome: 'c',
          thumbnailUrl: '',
          publicadoEm: DateTime(2026, 1, i + 1),
          views: views,
        );
    final videos = [
      v('O mistério do Passo Dyatlov', 900000, 0),
      v('O que realmente aconteceu no Passo Dyatlov?', 700000, 1),
      v('7 segredos de Chernobyl', 100000, 2),
      v('A verdade sobre Chernobyl', 90000, 3),
      v('Os túneis de Moscou', 80000, 4),
      v('Os túneis secretos do metrô', 85000, 5),
    ];
    final canal = Canal(
      id: 'c', nome: 'c', pais: 'RU', avatarUrl: '', criadoEm: DateTime(2024),
      inscritos: 100000, views: 1000000, totalVideos: 6, videos: videos,
    );
    final a = analisarCanal(CanalComVideos(canal: canal, videos: videos), idiomaOriginal: 'ru');
    expect(a.temasFortes.first.nome, 'Passo Dyatlov');
    expect(a.formatos.first.modelo, contains('[TEMA]'));
    expect(a.adaptacoes.any((x) => x.mercado == 'Brasil'), isTrue);
  });
}
