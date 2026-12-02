import 'package:flutter_test/flutter_test.dart';
import 'package:niche_finder/analise.dart';
import 'package:niche_finder/models.dart';

Canal canal({
  required int dias,
  required int inscritos,
  required int views,
  int videos = 20,
  List<int> viewsRecentes = const [],
}) =>
    Canal(
      id: 'x',
      nome: 'Teste',
      pais: 'BR',
      avatarUrl: '',
      criadoEm: DateTime.now().subtract(Duration(days: dias)),
      inscritos: inscritos,
      views: views,
      totalVideos: videos,
      videos: [
        for (var i = 0; i < viewsRecentes.length; i++)
          Video(
            id: 'v$i',
            titulo: 't',
            canalId: 'x',
            canalNome: 'Teste',
            thumbnailUrl: '',
            publicadoEm: DateTime.now(),
            views: viewsRecentes[i],
            inscritosCanal: inscritos,
          ),
      ],
    );

void main() {
  test('canal novo com muitas views está explodindo', () {
    // 90 dias, 3 milhões de views = 1 milhão por mês
    expect(canal(dias: 90, inscritos: 50000, views: 3000000).categoria, Categoria.explodindo);
  });

  test('canal pequeno com vídeo recente 5x maior que os inscritos tem alta tração', () {
    expect(canal(dias: 400, inscritos: 2000, views: 300000, viewsRecentes: [15000]).categoria,
        Categoria.altaTracao);
  });

  test('canal antigo não entra em alta tração só pelo total de views', () {
    expect(canal(dias: 2000, inscritos: 1000, views: 200000).categoria, isNull);
  });

  test('canal consolidado (muitos inscritos ou vídeos) nunca é oportunidade', () {
    expect(canal(dias: 100, inscritos: 800000, views: 90000000).categoria, isNull);
    expect(canal(dias: 300, inscritos: 40000, views: 9000000, videos: 900).categoria, isNull);
  });

  test('potencial forte: canal novo, pequeno e com poucos vídeos', () {
    expect(canal(dias: 300, inscritos: 8000, views: 200000, videos: 30).categoria, Categoria.potencialForte);
    // Mesmo canal com 400 vídeos: não é "potencial", é volume.
    expect(canal(dias: 300, inscritos: 8000, views: 200000, videos: 400).categoria, isNull);
    // Mesmo canal com 5 anos: já teve tempo, não é novidade.
    expect(canal(dias: 1900, inscritos: 8000, views: 200000, videos: 30).categoria, isNull);
  });

  test('canal parado não é oportunidade', () {
    expect(canal(dias: 2000, inscritos: 50000, views: 100000).categoria, isNull);
  });

  test('score viral', () {
    expect(calcularScoreViral(1), 50);
    expect(calcularScoreViral(10), 75);
    expect(calcularScoreViral(1000), 99);
  });
}
