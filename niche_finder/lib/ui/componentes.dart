import 'dart:math';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../analise.dart';
import '../models.dart';

class Cores {
  static const fundo = Color(0xFF141416);
  static const painel = Color(0xFF1C1C1F);
  static const card = Color(0xFF242428);
  static const borda = Color(0xFF303036);
  static const texto = Color(0xFFF2F2F2);
  static const fraco = Color(0xFF9A9AA2);
  static const azul = Color(0xFF2AA8FF);
  static const verde = Color(0xFF34D399);
  static const vermelho = Color(0xFFFF5A5F);
  static const laranja = Color(0xFFFFA940);
  static const roxo = Color(0xFFA78BFA);
}

extension CategoriaVisual on Categoria {
  String get nome => switch (this) {
        Categoria.explodindo => 'Explodindo',
        Categoria.subindoRapido => 'Subindo Rápido',
        Categoria.altaTracao => 'Alta Tração',
        Categoria.potencialForte => 'Potencial Forte',
      };
  IconData get icone => switch (this) {
        Categoria.explodindo => Icons.local_fire_department_outlined,
        Categoria.subindoRapido => Icons.trending_up,
        Categoria.altaTracao => Icons.rocket_launch_outlined,
        Categoria.potencialForte => Icons.auto_awesome_outlined,
      };
  Color get cor => switch (this) {
        Categoria.explodindo => Cores.vermelho,
        Categoria.subindoRapido => Cores.verde,
        Categoria.altaTracao => Cores.laranja,
        Categoria.potencialForte => Cores.roxo,
      };
  String get criterio => criterios[this]!;
}

/// 1234 -> 1.2K, 2800000 -> 2.8M
String compacto(num n) {
  String f(double v, String s) {
    var t = v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    if (t.endsWith('.0')) t = t.substring(0, t.length - 2);
    return '$t$s';
  }

  if (n >= 1e9) return f(n / 1e9, 'B');
  if (n >= 1e6) return f(n / 1e6, 'M');
  if (n >= 1e3) return f(n / 1e3, 'K');
  return n.round().toString();
}

Future<void> abrirLink(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

/// Abre o link direto no YouTube. Itens do modo demo são fictícios e não têm link.
void abrirNoYouTube(BuildContext context, {required bool demo, required String url}) {
  if (!demo) {
    abrirLink(url);
    return;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(
      backgroundColor: Cores.card,
      content: Text(
        'Este é um canal de EXEMPLO (modo demo) e não existe no YouTube. '
        'Configure a API key para ver canais reais com link direto.',
        style: TextStyle(color: Cores.texto),
      ),
    ));
}

class Painel extends StatelessWidget {
  const Painel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Cores.painel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Cores.borda),
      ),
      child: child,
    );
  }
}

class CabecalhoPainel extends StatelessWidget {
  const CabecalhoPainel({
    super.key,
    required this.icone,
    required this.titulo,
    required this.subtitulo,
    this.pontoVerde = false,
    this.trailing,
  });

  final IconData icone;
  final String titulo;
  final String subtitulo;
  final bool pontoVerde;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(colors: [Color(0xFF4FC3FF), Color(0xFF1E88E5)]),
            boxShadow: [BoxShadow(color: Cores.azul.withAlpha(90), blurRadius: 14)],
          ),
          child: Icon(icone, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Cores.texto)),
              const SizedBox(height: 2),
              Row(children: [
                if (pontoVerde) ...[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: Cores.verde, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(subtitulo,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Cores.fraco)),
                ),
              ]),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Ícone azul com brilho, usado nos destaques das telas.
class IconeGrande extends StatelessWidget {
  const IconeGrande({super.key, required this.icone, this.tamanho = 64, this.centralizar = true});
  final IconData icone;
  final double tamanho;
  final bool centralizar;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: centralizar ? Alignment.center : Alignment.centerLeft,
      child: Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(tamanho * 0.28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4FC3FF), Color(0xFF1E88E5)],
          ),
          boxShadow: [BoxShadow(color: Cores.azul.withAlpha(110), blurRadius: tamanho * 0.4)],
        ),
        child: Icon(icone, color: Colors.white, size: tamanho * 0.5),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.valor, required this.rotulo, this.cor, this.icone});
  final String valor;
  final String rotulo;
  final Color? cor;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Cores.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Cores.borda),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (icone != null) ...[Icon(icone, size: 18, color: cor), const SizedBox(width: 4)],
            Flexible(
              child: Text(valor,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w700, color: cor ?? Cores.texto)),
            ),
          ]),
          const SizedBox(height: 4),
          Text(rotulo, style: const TextStyle(fontSize: 12, color: Cores.fraco)),
        ],
      ),
    );
  }
}

/// Distribui os filhos em colunas que se ajustam à largura da tela.
class GradeResponsiva extends StatelessWidget {
  const GradeResponsiva({super.key, required this.larguraMin, required this.filhos, this.espaco = 12});
  final double larguraMin;
  final List<Widget> filhos;
  final double espaco;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final colunas = max(1, ((c.maxWidth + espaco) / (larguraMin + espaco)).floor());
      final largura = (c.maxWidth - espaco * (colunas - 1)) / colunas;
      return Wrap(
        spacing: espaco,
        runSpacing: espaco,
        children: [for (final f in filhos) SizedBox(width: largura, child: f)],
      );
    });
  }
}

/// Miniatura 16:9. Sem imagem (modo demo), mostra um degradê.
class Miniatura extends StatelessWidget {
  const Miniatura({super.key, required this.url, required this.semente, this.rotulo, this.selo});
  final String url;
  final int semente;
  final String? rotulo;
  final Widget? selo;

  static const _paletas = [
    [Color(0xFF3A2A1A), Color(0xFF8A5A2B)],
    [Color(0xFF0F2A3A), Color(0xFF2B6C8A)],
    [Color(0xFF2A1A3A), Color(0xFF6A4A9A)],
    [Color(0xFF1A2A22), Color(0xFF3F7A5A)],
    [Color(0xFF3A1A1E), Color(0xFF8A2B3A)],
  ];

  Widget _degrade() {
    final p = _paletas[semente.abs() % _paletas.length];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: p),
      ),
      child: Icon(Icons.play_circle_outline, color: Colors.white.withAlpha(110)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(fit: StackFit.expand, children: [
          url.isEmpty
              ? _degrade()
              : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _degrade()),
          if (rotulo != null)
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                    color: Colors.black.withAlpha(180), borderRadius: BorderRadius.circular(4)),
                child: Text(rotulo!, style: const TextStyle(fontSize: 10, color: Colors.white)),
              ),
            ),
          if (selo != null) Positioned(left: 4, top: 4, child: selo!),
        ]),
      ),
    );
  }
}

class Pilula extends StatelessWidget {
  const Pilula({
    super.key,
    required this.texto,
    this.icone,
    this.ativo = false,
    this.cor = Cores.azul,
    this.contador,
    this.onTap,
    this.dica,
  });

  final String texto;
  final IconData? icone;
  final bool ativo;
  final Color cor;
  final int? contador;
  final VoidCallback? onTap;
  final String? dica;

  @override
  Widget build(BuildContext context) {
    final corTexto = ativo ? cor : Cores.texto;
    final pilula = InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: ativo ? cor.withAlpha(35) : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: ativo ? cor.withAlpha(160) : Cores.borda),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icone != null) ...[Icon(icone, size: 16, color: corTexto), const SizedBox(width: 6)],
          Text(texto, style: TextStyle(fontSize: 13, color: corTexto)),
          if (contador != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: ativo ? cor.withAlpha(60) : Cores.card,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('$contador', style: TextStyle(fontSize: 11, color: corTexto)),
            ),
          ],
        ]),
      ),
    );
    return dica == null ? pilula : Tooltip(message: dica!, child: pilula);
  }
}

class Selo extends StatelessWidget {
  const Selo({super.key, required this.texto, required this.cor});
  final String texto;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withAlpha(30),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withAlpha(140)),
      ),
      child: Text(texto, style: TextStyle(fontSize: 11, color: cor)),
    );
  }
}

class CampoBusca extends StatelessWidget {
  const CampoBusca({super.key, required this.controller, required this.onBuscar, required this.dica});
  final TextEditingController controller;
  final VoidCallback onBuscar;
  final String dica;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onSubmitted: (_) => onBuscar(),
      style: const TextStyle(color: Cores.texto),
      decoration: InputDecoration(
        hintText: dica,
        hintStyle: const TextStyle(color: Cores.fraco),
        prefixIcon: const Icon(Icons.search, color: Cores.fraco),
        filled: true,
        fillColor: Cores.card,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Cores.borda),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Cores.azul),
        ),
      ),
    );
  }
}

class SeletorPeriodo extends StatelessWidget {
  const SeletorPeriodo({super.key, required this.dias, required this.onMudar});
  final int dias;
  final ValueChanged<int> onMudar;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      initialValue: dias,
      onSelected: onMudar,
      color: Cores.card,
      itemBuilder: (_) => [
        for (final d in const [7, 30, 90, 365])
          PopupMenuItem(value: d, child: Text('Últimos $d dias')),
      ],
      child: IgnorePointer(
        child: Pilula(texto: 'Últimos $dias dias', icone: Icons.schedule, ativo: true),
      ),
    );
  }
}

class EstadoLista extends StatelessWidget {
  const EstadoLista({super.key, required this.carregando, this.erro, required this.vazio});
  final bool carregando;
  final String? erro;
  final String vazio;

  @override
  Widget build(BuildContext context) {
    Widget filho;
    if (carregando) {
      filho = const CircularProgressIndicator();
    } else if (erro != null) {
      filho = Text(erro!, textAlign: TextAlign.center, style: const TextStyle(color: Cores.vermelho));
    } else {
      filho = Text(vazio, textAlign: TextAlign.center, style: const TextStyle(color: Cores.fraco));
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 40), child: Center(child: filho));
  }
}
