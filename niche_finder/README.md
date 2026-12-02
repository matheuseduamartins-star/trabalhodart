# Niche Finder: Assistente de Canal Dark

App em Flutter/Dart com três telas, usando a YouTube Data API v3:

- **Tela inicial**: escolhe a ferramenta.
- **Niche Finder**: nichos e canais com potencial e vídeos que estão viralizando.
  Clique num canal ou vídeo para abrir no YouTube.
- **Dobra de Nicho**: cole um canal de referência (link, @handle ou ID) e veja:
  - **DNA do canal**: palavras e padrões dos vídeos que estouraram (2x+ a mediana do canal);
  - **Mar de Ideias**: subnichos e ideias de vídeo;
  - **Dobra de Nicho**: o formato vencedor aplicado a outros nichos;
  - **Adaptação de mercado**: o formato com referências culturais de outros países.
  A lógica está em `lib/services/dobra_nicho.dart`. São regras em Dart, sem IA.

## Rodando com o botão Go Live

O Go Live mostra a versão compilada (`build/web`). Depois de mudar o código, rode
`flutter build web` e clique em Go Live de novo. Se aparecer a versão antiga,
recarregue com Ctrl+Shift+R.

## Como rodar no VS Code

1. Instale o Flutter: https://docs.flutter.dev/get-started/install/windows
2. No VS Code, instale a extensão **Flutter** (ela instala a extensão Dart junto).
3. Abra a pasta `niche_finder` no VS Code (Arquivo > Abrir Pasta).
4. No terminal do VS Code, rode uma vez para criar as pastas de plataforma:
   ```
   flutter create .
   flutter pub get
   ```
5. No canto inferior direito, escolha o dispositivo **Chrome** e aperte **F5**.

Sem chave da API, o app abre em **modo demo**, com dados de exemplo fictícios,
o que é bom para apresentar sem internet.

## Usando dados reais (chave da API grátis)

1. Acesse https://console.cloud.google.com e crie um projeto.
2. Vá em "APIs e serviços" > "Biblioteca", busque **YouTube Data API v3** e clique em Ativar.
3. Vá em "Credenciais" > "Criar credenciais" > "Chave de API".
4. No app, clique em **API key** e cole a chave.
   Outra opção: troque `COLE_SUA_CHAVE_AQUI` no `.vscode/launch.json` e rode
   "Niche Finder (com API key)".

> Não publique sua chave no GitHub nem no trabalho impresso.
> A cota grátis é de 10.000 unidades por dia. Cada busca gasta cerca de 102,
> o que dá umas 95 buscas por dia.

## Ligando a IA (Google Gemini, grátis)

A IA é usada em dois lugares.

1. Entre em https://aistudio.google.com/apikey com sua conta Google.
2. Clique em "Create API key" e copie a chave. Não precisa de cartão.
3. No app, clique em **Ligar IA** e cole a chave.

**Dobra de Nicho** (`lib/services/ia_dobra.dart`), em 3 etapas:

1. **Estudo:** a IA recebe os números do canal (mediana, outliers, palavras que performam) e os títulos.
   Ela explica a anatomia dos ganchos que estouraram (gatilho, conflito, lacuna, palavras de choque)
   e escreve 25 ideias candidatas.
2. **Mercados:** o app busca no YouTube os títulos que estão estourando nesse tipo de história em
   3 países (com o termo de busca e o código do país sugeridos pela IA).
3. **Seleção:** a IA dá nota de 0 a 10 a cada ideia usando um **gabarito** (revelação concreta,
   situação nova, final em aberto, respeito aos dados, sem clichês), fica com as 10 melhores e
   adapta a HISTÓRIA para cada país a partir dos títulos reais de lá.

Custo por canal: 2 pedidos ao Gemini e cerca de 300 unidades da cota do YouTube (3 buscas).

**Canal sem vídeos** (`lib/services/ia_canal_novo.dart`): sem vídeos não há números do próprio canal,
então a IA lê o nome e a descrição do canal (e o que você escrever no campo "Sobre o que é o canal?"),
define o nicho e 3 buscas, e o app procura no YouTube os vídeos de concorrentes que mais superaram
o tamanho do próprio canal. A IA estuda esses concorrentes, indica quem vale estudar e escreve as ideias
para os primeiros vídeos, com o mesmo gabarito. Custa 3 pedidos ao Gemini e cerca de 600 unidades
do YouTube. No modo demo, digite um nome com "novo" (ex.: `@meucanalnovo`).

**Niche Finder** (`lib/services/ia_nicho.dart`): o botão **Estudar nicho** manda os canais da busca
(idade, inscritos, vídeos, views por mês e os vídeos encontrados) e pede um veredito sincero:
nota de 0 a 10, se vale a pena para um canal NOVO, quais canais são oportunidade de verdade,
quais já são consolidados, brechas, como entrar e riscos. Custa 1 pedido ao Gemini.

- Sem chave, ou se o limite acabar, o app mostra a análise feita só por regras.
- As duas chaves ficam salvas só no seu navegador. No plano grátis, o Google pode usar
  os textos enviados para melhorar a IA. Aqui são só títulos públicos do YouTube.

## Como funciona (para a apresentação)

1. O app busca no YouTube os vídeos **mais vistos** de um tema no período escolhido.
2. Pega as estatísticas desses vídeos e dos canais que os publicaram.
3. Classifica cada canal em `lib/analise.dart`:

| Aba | Regra |
|---|---|
| Explodindo | canal com até 6 meses e 300 mil+ views por mês |
| Subindo Rápido | canal com até 1 ano e 100 mil+ views por mês |
| Alta Tração | menos de 100 mil inscritos, até 3 anos, e um vídeo recente com 5x+ mais views que os inscritos |
| Potencial Forte | até 2 anos, menos de 50 mil inscritos, até 80 vídeos e 3 mil+ views por vídeo |

Canais com 500 mil+ inscritos ou 500+ vídeos nunca entram nas abas: já são consolidados,
não são "potencial" para quem vai começar.

4. **Score viral** (1 a 99): compara as views do vídeo com os inscritos do canal.
   Um vídeo com 10x mais views que inscritos recebe 75 pontos; com 100x, recebe 99.
   Se um canal pequeno faz um vídeo enorme, o **tema** está em alta.
5. **Competição**: mediana de inscritos dos canais do nicho
   (menos de 10 mil = baixa; menos de 100 mil = média; acima disso = alta).

## Estrutura

```
lib/
  main.dart                    tela principal e chave da API
  models.dart                  classes Video e Canal
  analise.dart                 regras de classificação e score
  services/youtube_service.dart  chamadas à API do YouTube
  services/dados_demo.dart     dados de exemplo (modo demo)
  services/dobra_nicho.dart    análise por regras da Dobra de Nicho
  services/gemini.dart         chamadas à IA do Google Gemini
  services/ia_dobra.dart       pedido enviado à IA e leitura da resposta
  ui/componentes.dart          cores e widgets reutilizáveis
  ui/niche_finder_panel.dart   painel "Niche Finder"
  ui/viral_panel.dart          painel "Vídeos Virais"
test/analise_test.dart         testes das regras
```

## Limitações (seja honesto na apresentação)

- A API não informa se um canal é "faceless" nem se é monetizado.
  Por isso, o app não mostra esses dados.
- A API não guarda histórico, então o crescimento é estimado pela idade do canal.
