# Meme Organizer — Histórico do Projeto

## 1a3364f — Fallback /sdcard/gallery_import.json para import via ADB
- `importFromGallery()`: se `gallery_import.json` não existir na app data dir,
  tenta `/sdcard/gallery_import.json` (útil para importação via ADB em release builds
  onde `run-as` não funciona)

## 02d3bb6 — Fix parsing XMP dc:subject (rdf:Bag/rdf:li)
- `_readXmpSubject()`: regex original não capturava estrutura
  `<dc:subject><rdf:Bag><rdf:li>tag</rdf:li>...</rdf:Bag></dc:subject>`
- Agora busca `rdf:li` elements dentro de `dc:subject`
- Fix: índices relativos ao substring `xmp` (não string completa do arquivo)

## 0f1f89a — Ler EXIF UserComment e XMP dc:subject como tags na import
- `_readExifUserComment()`: lê `imgData.exif.imageIfd.userComment` (package `image` v4.3.0)
- `_readXmpSubject()`: busca `<?xpacket...?>` no arquivo e extrai `dc:subject`
- `_readMetadataTags()`: fallback EXIF → XMP → tags vazias
- Integrado em `addMeme()`, `addMany()`, `_discoverImages()`
- Build: JDK 21 (JDK 17 sem javac), `JAVA_HOME=/usr/lib/jvm/java-21-openjdk`

## b8c1fe6 — Lixeira, Duplicados, OCR local e Smart Folders
- **Lixeira (soft delete)**: excluir agora move o arquivo para `memes/.trash/` e
  marca `deletedAt` no registro. `moveToTrash` / `restoreMeme` / `deletePermanently`
  / `emptyTrash`. Tela dedicada (restaurar, excluir de vez, esvaziar) + auto-purge
  de itens com mais de 30 dias no `init`.
- **Duplicados**: `findDuplicates()` agrupa imagens idênticas por MD5 (pacote
  `crypto`). Tela com grupo "original + cópias" e botão "manter 1, lixeirar N".
- **OCR local (offline)**: `google_mlkit_text_recognition` extrai texto na import
  (background, não bloqueia) e salva em `Meme.ocrText`. A busca agora também
  casa por OCR.
- **Smart Folders**: pastas que reúnem memes por tags (AND) e atualizam sozinhas.
  `SmartFolder` model + CRUD no provider + `smart_folders.json`. Chip no appbar
  ao entrar numa pasta; CRUD na tela "Pastas".
- **UI**: ícones de Duplicados e Lixeira no appbar; menu de "Pastas"; chip da
  pasta ativa; textos de confirmação atualizados ("mover para lixeira", undo).
- **Testes**: 48 testes (model: +ocrText/deletedAt/SmartFolder; provider:
  trash, smart folders, duplicates, busca por OCR). Todos passando.

## 9494c5e — dark mode auto (3 estados), ícone personalizado, 28 testes unitários
- **Dark mode automático**: ciclo system → dark → light → system, default `ThemeMode.system`
- Ícone dinâmico no appbar: `palette` (system), `dark_mode` (dark), `light_mode` (light)
- Persistência em `theme_mode.json`
- **Ícone do app**: PIL 512px → 5 densidades mipmaps (mdpi, hdpi, xhdpi, xxhdpi, xxxhdpi)
- **Testes unitários**: 28 testes (5 model + 23 provider), todos passando
  - Model: roundtrip JSON, defaults, copyWith, UTC timezone
  - Provider: CRUD, multi-select (delete, favoritar em lote), tags (add/remove/filter/AND/count), theme mode (default/ciclo/persistência), search (caption + tags)
- **Bug fixes no provider (race conditions reveladas pelos testes)**:
  - `deleteMeme`, `deleteSelected`, `removeTagFromAll`, `toggleFavorite`, `toggleFavoriteSelected` → `Future` + `await _persist()`
  - `toggleThemeMode()` agora chama `_persistTheme()`
  - `_themeMode` default: `light` → `system`
  - `_persist()` cria o diretório se não existir
  - `init({String? appDirPath})` aceita diretório customizado para isolar testes de `path_provider`
  - Extraído `_updateMemeSync` para `toggleFavorite` atualizar em memória antes de persistir
- `requisitos.md` atualizado (seção tema + seção testes)

## d2d10c9 — remover tag de meme individual + excluir tag inteira no filtro
- Chips de tag na tela de detalhes: `X` remove a tag daquele meme (com confirmação)
- Chip de filtro no feed: `label_off` exclui a tag de TODOS os memes (com confirmação)
- `removeTagFromAll()` no provider

## f482894 — dupla confirmação no delete em lote
- 2 dialogs antes de excluir em lote
- Update requisitos

## 56b52aa — multi-seleção no feed
- Checkbox circular no card
- Barra de ações em lote (selecionar todos, tag em lote, favoritar, excluir)
- FAB some quando há seleção

## 15aff7a — 13 melhorias
- Thumbnails 400px (geradas automaticamente via `image` package)
- Delete com undo (snackbar 5s)
- Multi-tag filter (chips no appbar)
- Long press com bottom sheet de ações
- Drag fix (reordenação manual)

## c17b234 — dark mode fix, tags clicáveis, export/import
- Tags clicáveis no feed filtram o feed
- Exportar/importar acervo em ZIP (archive + file_picker)
- Tela de estatísticas (memes, tags, favoritos, tamanho MB)

## b3f1892 — screenshots + decisões de projeto

## 760718b — exportar/importar acervo em ZIP

## 0476b19 — README inicial

## 0e46edd — app completo (base)
- Feed grid 2 colunas, add múltiplas imagens, tags reordenáveis, ordenação manual
