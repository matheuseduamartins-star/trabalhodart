import 'package:flutter/material.dart';

import '../models.dart';
import '../services/dados_demo.dart';
import '../services/youtube_service.dart';
import 'componentes.dart';

/// Painel da direita: vídeos que tiveram muito mais views que o normal do canal.
class ViralPanel extends StatefulWidget {
  const ViralPanel({super.key, required this.service});
  final YouTubeService? service;

  @override
  State<ViralPanel> createState() => _ViralPanelState();
}

class _ViralPanelState extends State<ViralPanel> {
  final _termo = TextEditingController(text: 'true crime');
  int _dias = 7;
  bool _so100k = false;
  bool _multiIdioma = true;
  bool _carregando = false;
  String? _erro;
  List<Video> _videos = [];

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _termo.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final termo = _termo.text.trim();
    if (termo.isEmpty) return;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final service = widget.service;
      final r = service == null
          ? gerarDemo(termo, dias: _dias)
          : await service.buscar(termo: termo, dias: _dias, idioma: _multiIdioma ? null : 'pt');
      if (!mounted) return;
      setState(() => _videos = r.videos);
    } catch (e) {
      if (!mounted) return;
      setState(() => _erro = e.toString());
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  /// Filtros aplicados na lista já baixada (não gastam cota da API).
  List<Video> get _filtrados {
    final lista = _videos.where((v) {
      if (_so100k && v.views < 100000) return false;
      if (!_multiIdioma && v.idioma.isNotEmpty && !v.idioma.startsWith('pt')) return false;
      return true;
    }).toList();
    lista.sort((a, b) => b.scoreViral.compareTo(a.scoreViral));
    return lista;
  }

  @override
  Widget build(BuildContext context) {
    final lista = _filtrados;
    return Painel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CabecalhoPainel(
            icone: Icons.local_fire_department,
            titulo: 'Vídeos Virais',
            subtitulo: 'Encontre o que está explodindo agora.',
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SeletorPeriodo(
              dias: _dias,
              onMudar: (d) {
                setState(() => _dias = d);
                _buscar();
              },
            ),
            Pilula(
              texto: '+100K views',
              icone: Icons.visibility_outlined,
              ativo: _so100k,
              onTap: () => setState(() => _so100k = !_so100k),
            ),
            Pilula(
              texto: _multiIdioma ? 'Multi-idioma' : 'Só português',
              icone: Icons.language,
              ativo: !_multiIdioma,
              onTap: () {
                setState(() => _multiIdioma = !_multiIdioma);
                _buscar();
              },
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: CampoBusca(controller: _termo, onBuscar: _buscar, dica: 'Tema do vídeo')),
            const SizedBox(width: 8),
            FilledButton(onPressed: _carregando ? null : _buscar, child: const Text('Buscar')),
          ]),
          const SizedBox(height: 16),
          if (_carregando || _erro != null || lista.isEmpty)
            EstadoLista(
              carregando: _carregando,
              erro: _erro,
              vazio: 'Nenhum vídeo encontrado com esses filtros.',
            )
          else
            for (final v in lista.take(20)) _ItemVideo(video: v, nicho: _termo.text.trim()),
        ],
      ),
    );
  }
}

class _ItemVideo extends StatelessWidget {
  const _ItemVideo({required this.video, required this.nicho});
  final Video video;
  final String nicho;

  @override
  Widget build(BuildContext context) {
    final mult = video.multiplicador;
    final multTexto = mult >= 10 ? mult.toStringAsFixed(0) : mult.toStringAsFixed(1);

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => abrirNoYouTube(context, demo: video.ehDemo, url: video.url),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 120,
            child: Miniatura(
              url: video.thumbnailUrl,
              semente: video.id.hashCode,
              selo: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(color: Cores.azul, borderRadius: BorderRadius.circular(5)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.local_fire_department, size: 11, color: Colors.white),
                  Text(' ${video.scoreViral}',
                      style: const TextStyle(
                          fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(video.titulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: Cores.texto)),
              const SizedBox(height: 6),
              Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Tooltip(
                  message: 'Abrir canal no YouTube',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => abrirNoYouTube(context, demo: video.ehDemo, url: video.canalUrl),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration:
                          BoxDecoration(color: Cores.card, borderRadius: BorderRadius.circular(6)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(video.canalNome,
                            style: const TextStyle(fontSize: 11, color: Cores.texto)),
                        const SizedBox(width: 4),
                        const Icon(Icons.open_in_new, size: 11, color: Cores.fraco),
                      ]),
                    ),
                  ),
                ),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.visibility_outlined, size: 13, color: Cores.fraco),
                  const SizedBox(width: 3),
                  Text(compacto(video.views),
                      style: const TextStyle(fontSize: 12, color: Cores.fraco)),
                ]),
                Tooltip(
                  message: 'Views do vídeo ÷ inscritos do canal',
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.trending_up, size: 13, color: Cores.verde),
                    const SizedBox(width: 3),
                    Text('${multTexto}x inscritos',
                        style: const TextStyle(
                            fontSize: 12, color: Cores.verde, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
