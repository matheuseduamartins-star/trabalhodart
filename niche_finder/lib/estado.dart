import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/gemini.dart';
import 'services/youtube_service.dart';

/// Chave da YouTube Data API, compartilhada por todas as telas.
/// Pode vir do launch.json (--dart-define=YT_API_KEY=...) ou do botão "API key".
final chaveApi = ValueNotifier<String>(const String.fromEnvironment('YT_API_KEY'));

/// Chave do Google Gemini (IA). Grátis em aistudio.google.com.
final chaveGemini = ValueNotifier<String>(const String.fromEnvironment('GEMINI_API_KEY'));

/// null = modo demonstração (dados de exemplo).
YouTubeService? servicoAtual() => chaveApi.value.isEmpty ? null : YouTubeService(chaveApi.value);

/// null = sem IA (o app usa só as regras).
Gemini? iaAtual() => chaveGemini.value.isEmpty ? null : Gemini(chaveGemini.value);

/// Lê as chaves salvas no navegador e passa a salvar sempre que mudarem.
/// Assim você não precisa colar as chaves toda vez que abre o app.
Future<void> carregarChaves() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    void ligar(ValueNotifier<String> chave, String nome) {
      final salva = prefs.getString(nome) ?? '';
      if (chave.value.isEmpty && salva.isNotEmpty) chave.value = salva;
      chave.addListener(() => prefs.setString(nome, chave.value));
    }

    ligar(chaveApi, 'yt_api_key');
    ligar(chaveGemini, 'gemini_api_key');
  } catch (_) {
    // Sem armazenamento (ex.: nos testes): segue sem salvar.
  }
}
