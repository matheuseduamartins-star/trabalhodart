import 'package:flutter/material.dart';

import '../estado.dart';
import 'componentes.dart';

/// Barra do topo de todas as telas: ícone, título, modo (demo/real) e botão da chave.
class BarraTopo extends StatelessWidget {
  const BarraTopo({
    super.key,
    required this.icone,
    required this.titulo,
    required this.subtitulo,
    this.voltar = true,
  });

  final IconData icone;
  final String titulo;
  final String subtitulo;
  final bool voltar;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      if (voltar) ...[
        IconButton(
          tooltip: 'Voltar ao início',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back, color: Cores.texto),
        ),
        const SizedBox(width: 4),
      ],
      Expanded(child: CabecalhoPainel(icone: icone, titulo: titulo, subtitulo: subtitulo)),
      const SizedBox(width: 12),
      ValueListenableBuilder<String>(
        valueListenable: chaveApi,
        builder: (_, chave, __) => Selo(
          texto: chave.isEmpty ? 'MODO DEMO · dados de exemplo' : 'Dados reais do YouTube',
          cor: chave.isEmpty ? Cores.laranja : Cores.verde,
        ),
      ),
      const SizedBox(width: 10),
      ValueListenableBuilder<String>(
        valueListenable: chaveGemini,
        builder: (_, chave, __) => OutlinedButton.icon(
          onPressed: () => configurarChaveIA(context),
          style: chave.isEmpty
              ? null
              : OutlinedButton.styleFrom(
                  foregroundColor: Cores.roxo,
                  side: BorderSide(color: Cores.roxo.withAlpha(150)),
                ),
          icon: const Icon(Icons.auto_awesome, size: 16),
          label: Text(chave.isEmpty ? 'Ligar IA' : 'IA ligada'),
        ),
      ),
      const SizedBox(width: 10),
      OutlinedButton.icon(
        onPressed: () => configurarChave(context),
        icon: const Icon(Icons.key, size: 16),
        label: const Text('API key'),
      ),
    ]);
  }
}

Future<void> configurarChave(BuildContext context) => _dialogoChave(
      context,
      chave: chaveApi,
      titulo: 'Chave da YouTube Data API',
      instrucoes: 'Crie uma chave grátis no Google Cloud Console\n'
          '(APIs e serviços > ativar "YouTube Data API v3" > Credenciais).\n'
          'Deixe vazio para usar o modo demonstração.',
      link: 'https://console.cloud.google.com/apis/library/youtube.googleapis.com',
    );

Future<void> configurarChaveIA(BuildContext context) => _dialogoChave(
      context,
      chave: chaveGemini,
      titulo: 'Chave do Google Gemini (IA)',
      instrucoes: 'A IA lê os títulos e números do canal e escreve a análise, as ideias, '
          'as dobras e as adaptações.\n\n'
          '1. Entre em aistudio.google.com com sua conta Google\n'
          '2. Clique em "Get API key" > "Create API key"\n'
          '3. Cole a chave aqui. É grátis e não precisa de cartão.\n\n'
          'A chave fica salva só neste navegador. Deixe vazio para desligar a IA.',
      link: 'https://aistudio.google.com/apikey',
    );

Future<void> _dialogoChave(
  BuildContext context, {
  required ValueNotifier<String> chave,
  required String titulo,
  required String instrucoes,
  required String link,
}) async {
  final ctrl = TextEditingController(text: chave.value);
  final nova = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Cores.painel,
      title: Text(titulo),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(instrucoes, style: const TextStyle(color: Cores.fraco, fontSize: 13, height: 1.4)),
            TextButton.icon(
              onPressed: () => abrirLink(link),
              icon: const Icon(Icons.open_in_new, size: 14),
              label: const Text('Abrir a página da chave'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'API key'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Salvar')),
      ],
    ),
  );
  ctrl.dispose();
  if (nova != null) chave.value = nova;
}
