# Meme Organizer — Requisitos

## Visão Geral
App Android para organizar coleções de memes. Armazenamento 100% local (nada vai para a internet). MVVM com ChangeNotifier (provider).

## Funcionalidades

### Feed (tela principal)
- Grid 2 colunas com thumbnail (400px), legenda (2 linhas) e tags
- Estado vazio com mensagem "Nenhum meme ainda"
- Botão "Adicionar" (FAB) no canto inferior direito
- Favoritos aparecem com coração vermelho no card
- **Filtro "Recentes"**: chip com ícone de relógio na barra de filtros (após "Limpar") — mostra apenas memes dos últimos 7 dias
- **Long press** no card abre bottom sheet com ações rápidas:
  - Favoritar/Desfavoritar
  - Compartilhar (share nativo)
  - Editar (dialog legenda/tags)
  - Excluir com **Desfazer** no snackbar
- **Multi-tag filter**: filtro ativo aparece como chip na AppBar com X pra limpar
- **Manual (arrastar com o dedo)**
  - Selecionar no menu de ordenação → entra em modo reordenação (lista single-column)
  - AppBar muda pra "Arraste para reordenar" com botão X pra concluir
  - Cada item ganha alça de arrastar (drag handle)
  - Ao concluir: "Ordem salva!" e **mantém a ordem manual** (não volta pra data)
  - Ordem persistida no JSON (`manualOrder` em cada meme)
- **Thumbnails**: cards usam imagem 400px (gerada automaticamente via `image` package), fallback pra original se não existir
- **Multi-seleção**: checkbox circular no canto inferior direito de cada card
  - Tap no checkbox (ou no card, quando já tem seleção ativa) alterna seleção
  - Card selecionado ganha borda primária + elevation 4
  - **Barra de ações** (primaryContainer) aparece no topo quando há seleção:
    - Selecionar todos / Desmarcar todos
    - Adicionar tag em lote (dialog)
    - Favoritar/Desfavoritar todos
    - **Excluir com dupla confirmação** (2 dialogs) + Desfazer no snackbar
    - Limpar seleção (X)
  - FAB some quando há seleção ativa

### Adicionar meme
- Seleção de imagem da galeria (múltiplas) ou câmera (1 por vez)
- **Moldura vazia ("Escolha imagens") abre galeria ao toque** (mesma ação do botão "Galeria" no FAB)
- Múltiplas imagens compartilham as mesmas tags e legenda
- Grid de preview (3 colunas) com remoção individual (X)
- Badge "+N" indicando total selecionado
- Campo de legenda (até 3 linhas)
- Campo de tags (separadas por vírgula)
- Botão "Salvar" / "Salvar N memes"
- Thumbnail 400px gerada automaticamente ao salvar

### Detalhes do meme
- Imagem original com zoom (pinch, 1x a 4x)
- Legenda e tags (tags clicáveis → filtram feed)
- Data de adição
- Botões: compartilhar, favoritar, editar, excluir, **copiar para clipboard**
- **Excluir sem confirm** — exclui direto com "Desfazer" no snackbar
- No feed: toque na tag embaixo do meme → filtra o feed por aquela tag

### Buscar
- Busca por legenda, **tag** ou **OCR** (texto extraído da imagem)
- Campo de busca no appbar (substitui título)
- Ícone de limpar busca

### Tags
- Tela de tags com contagem de memes por tag
- **Multi-select**: tocar em tags alterna o filtro (múltiplas ao mesmo tempo, OR — mostra quem tem QUALQUER das tags selecionadas)
- Checkmark nas tags ativas
- Não fecha a tela ao selecionar (permite selecionar várias)
- **Reordenar**: ícone de arrastar → modo drag-and-drop com `ReorderableListView`
- Ordem personalizada persistida em `tag_order.json`
- Ícone para limpar todos os filtros ativos
- **Chips de filtro no feed**: quando há tags ativas, cada tag aparece como chip individual no appbar
  - `X` → remove a tag do filtro (toggle off)
  - `label_off` → exclui a tag de TODOS os memes (com confirmação)
  - `clear_all` → limpa todos os filtros
- **Remover tag de meme individual** (tela de detalhes):
  - Cada tag aparece como `ActionChip` com ícone `label`
  - Tocar → alterna filtro (como antes)
  - `X` no chip → remove a tag deste meme (com confirmação)

### Favoritos
- Toggle via tela de detalhes (coração)
- Toggle via long press no feed
- Indicado no feed com coração vermelho

### Compartilhar
- Share nativo Android (WhatsApp, e-mail, etc.)
- Envia imagem + legenda como texto
- Disponível no detalhes, no long press do feed

### Clipboard
- Botão "Copiar" (ícone `copy`) na tela de detalhes
- Cópia a imagem (bytes) + caminho do arquivo (text/plain) para o clipboard Android
- Usa `FlutterClipboard.copyMultiple()` do package `clipboard` 2.0.2
- Disponível apenas na tela de detalhes

### Editar
- Dialog com campos de legenda e tags
- Mantém a imagem original
- Disponível no detalhes e no long press do feed

### Excluir
- **Soft-delete**: excluir marca o meme como lixeira no DB — o arquivo de imagem **não é movido nem apagado** (fica no celular)
- **Excluir individual** (detalhes, long press): exclui direto com "Desfazer" no snackbar (5s)
- **Excluir em lote** (multi-seleção): **dupla confirmação** — 2 dialogs antes de excluir
  - 1º: "Excluir N memes selecionados?" → Cancelar / Excluir
  - 2º: "Tem certeza? Serão movidos N meme(s) para a lixeira (podem ser restaurados)" → Voltar / Mover para lixeira
  - Após confirmação: excluir + "Desfazer" no snackbar (5s)
- **"Desfazer"** restaura o meme (arquivo nunca foi tocado, só o flag no DB)
- **Limpar lixeira** remove do DB (thumbnails são apagadas; arquivos de imagem permanecem no celular)

### Tema
- **Dark mode automático** (3 estados): `ThemeMode.system` → `dark` → `light` → `system` (ciclo ao tocar no ícone)
- Default: `ThemeMode.system` (segue o sistema)
- Ícone dinâmico no appbar: `palette` (system), `dark_mode` (dark), `light_mode` (light)
- Persistido em `theme_mode.json`
- Provider expõe `themeMode`, `toggleThemeMode()`, `_persistTheme()`

### Exportar/Importar
- Botão de menu no appbar: "Exportar backup" e "Importar backup"
- Exporta um ZIP contendo memes.json + todas as imagens
- Importar: seleciona um ZIP (file_picker) e restaura memes + imagens
- Compartilhamento do ZIP via share nativo (share_plus)
- Mostra estatísticas do acervo: memes, tags, favoritos, **tamanho total das imagens (MB)**
- Deps: archive 3.6.1, file_picker 8.3.7

### Ajuda
- Botão "?" (help_outline) no appbar
- Tela "Como usar" com descrição de cada funcionalidade:
  - Adicionar, buscar, tags, favoritar, compartilhar, zoom, editar, excluir
  - Tema escuro, reordenar manual, exportar/importar, long press
- Nota de privacidade: "Tudo fica salvo no seu celular"

## Stack Técnica
- Flutter (Dart), Material 3
- provider (ChangeNotifier, MVVM)
- image_picker (galeria/câmera)
- image 4.3.0 (thumbnails 400px)
- share_plus (compartilhar)
- clipboard 2.0.2 (copiar imagem para clipboard)
- path_provider (armazenamento local)
- archive 3.6.1 (ZIP export/import)
- file_picker 8.3.7 (selecionar ZIP p/ importar)
- uuid (IDs únicos)
- intl (datas)
- JSON local (memes.json) + cópia das imagens em docs/memes/ + thumbs/

## Arquitetura
```
lib/
├── main.dart              # Entry point, tema, provider
├── models/
│   └── meme.dart          # Model + encode/decode JSON + thumbPath
├── providers/
│   └── meme_provider.dart # Estado global (CRUD, busca, tags multi, filter, thumb)
└── screens/
    ├── feed_screen.dart   # Grid + appbar + FAB + long press + reorder
    ├── add_meme_screen.dart # Seleção múltipla + formulário
    ├── detail_screen.dart   # Zoom + ações + delete com undo
    ├── tags_screen.dart     # Lista de tags multi-select
    ├── import_export_screen.dart # Exportar/Importar backup ZIP
    └── help_screen.dart     # Ajuda completa
```

## Instalação
- **USB**: `adb install build/app/outputs/flutter-apk/app-release.apk`
- **APK**: transferir e instalar manualmente (permissão "apps desconhecidos")

## Testes Unitários
- `flutter test` — 61 testes (model + provider)
- Provider: CRUD, multi-select (delete, favoritar em lote), tags (add/remove/filter/**OR**/count), theme mode (default/ciclo/persistência), search (caption + tags + OCR), **recentes (últimos 7 dias)**, trash (soft-delete, restore, empty, auto-purge), smart folders, duplicates (MD5), OCR reclassify
- Model: roundtrip JSON, defaults, copyWith, UTC timezone
- Provider recebe `appDirPath` opcional em `init()` para isolar testes de `path_provider`
- Métodos de mutação (`deleteMeme`, `deleteSelected`, `removeTagFromAll`, `toggleFavorite`, `toggleFavoriteSelected`) retornam `Future` e fazem `await _persist()` para evitar race conditions

## Build
- Flutter SDK: `~/Source/flutter`
- Android SDK: `~/android-sdk`
- Java 21: `/usr/lib/jvm/java-21-openjdk`
- NDK 28.2.13676358
- Build: `flutter build apk --release`
