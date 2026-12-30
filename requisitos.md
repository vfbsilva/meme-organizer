# Meme Organizer — Requisitos

## Visão Geral
App Android para organizar coleções de memes. Armazenamento 100% local (nada vai para a internet). MVVM com ChangeNotifier (provider).

## Funcionalidades

### Feed (tela principal)
- Grid 2 colunas com thumbnail, legenda (2 linhas) e tags
- Estado vazio com mensagem "Nenhum meme ainda"
- Botão "Adicionar" (FAB) no canto inferior direito
- Favoritos aparecem com coração vermelho no card
- **Manual (arrastar com o dedo)**
  - Selecionar no menu de ordenação → entra em modo reordenação
  - AppBar muda pra "Arraste para reordenar" com botão X pra concluir
  - Cada card ganha ícone de arrastar (drag handle) no canto superior esquerdo
  - Tocar e arrastar os cards em qualquer posição do grid
  - Ao concluir: "Ordem salva!" e volta pro modo data
  - Ordem persistida no JSON (`manualOrder` em cada meme)

### Adicionar meme
- Seleção de imagem da galeria (múltiplas) ou câmera (1 por vez)
- Múltiplas imagens compartilham as mesmas tags e legenda
- Grid de preview (3 colunas) com remoção individual (X)
- Badge "+N" indicando total selecionado
- Campo de legenda (até 3 linhas)
- Campo de tags (separadas por vírgula)
- Botão "Salvar" / "Salvar N memes"

### Detalhes do meme
- Imagem com zoom (pinch, 1x a 4x)
- Legenda e tags (tags clicáveis → filtram feed)
- Data de adição
- Botões: compartilhar, favoritar, editar, excluir
- No feed: toque na tag embaixo do meme → filtra o feed por aquela tag

### Buscar
- Busca por legenda ou tag
- Campo de busca no appbar (substitui título)
- Ícone de limpar busca

### Tags
- Tela de tags com contagem de memes por tag
- Tocar em tag filtra o feed
- Tocar de novo desmarca
- **Reordenar**: ícone de arrastar → modo drag-and-drop com `ReorderableListView`
- Ordem personalizada persistida em `tag_order.json`
- Ícone para limpar filtro ativo

### Favoritos
- Toggle via tela de detalhes (coração)
- Indicado no feed com coração vermelho

### Compartilhar
- Share nativo Android (WhatsApp, e-mail, etc.)
- Envia imagem + legenda como texto

### Editar
- Dialog com campos de legenda e tags
- Mantém a imagem original

### Excluir
- Dialog de confirmação
- Apaga também o arquivo de imagem

### Tema
- Light/Dark mode via ícone lua no appbar (MemeProvider.themeMode, persistido em theme_mode.json)

### Exportar/Importar
- Botão de menu no appbar: "Exportar backup" e "Importar backup"
- Exporta um ZIP contendo memes.json + todas as imagens
- Importar: seleciona um ZIP (file_picker) e restaura memes + imagens
- Compartilhamento do ZIP via share nativo (share_plus)
- Deps: archive 3.6.1, file_picker 8.3.7

### Ajuda
- Botão "?" (help_outline) no appbar
- Tela "Como usar" com descrição de cada funcionalidade
- Nota de privacidade: "Tudo fica salvo no seu celular"

## Stack Técnica
- Flutter (Dart), Material 3
- provider (ChangeNotifier, MVVM)
- image_picker (galeria/câmera)
- share_plus (compartilhar)
- path_provider (armazenamento local)
- archive 3.6.1 (ZIP export/import)
- file_picker 8.3.7 (selecionar ZIP p/ importar)
- uuid (IDs únicos)
- intl (datas)
- JSON local (memes.json) + cópia das imagens em docs/memes/

## Arquitetura
```
lib/
├── main.dart              # Entry point, tema, provider
├── models/
│   └── meme.dart          # Model + encode/decode JSON
├── providers/
│   └── meme_provider.dart # Estado global (CRUD, busca, tags, filter)
└── screens/
    ├── feed_screen.dart   # Grid + appbar + FAB
    ├── add_meme_screen.dart # Seleção múltipla + formulário
    ├── detail_screen.dart   # Zoom + ações
    ├── tags_screen.dart     # Lista de tags
    ├── import_export_screen.dart # Exportar/Importar backup ZIP
    └── help_screen.dart     # Ajuda
```

## Instalação
- **USB**: `adb install build/app/outputs/flutter-apk/app-release.apk`
- **APK**: transferir e instalar manualmente (permissão "apps desconhecidos")

## Build
- Flutter SDK: `~/Source/flutter`
- Android SDK: `~/android-sdk`
- Java 21: `/usr/lib/jvm/java-21-openjdk`
- NDK 28.2.13676358
- Build: `flutter build apk --release`
