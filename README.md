# Meme Organizer

App Android local para organizar sua coleção de memes. Sem conta, sem nuvem, sem internet — tudo fica no seu celular.

## A ideia

Você tem 200 memes salvos no Downloads e não acha mais nenhum. O Meme Organizer resolve isso: você importa os memes, dá uma legenda e tags, e depois busca/filtra na hora. É como um gerenciador de arquivos, mas feito pra rir.

## Screenshots

| Adicionar meme | Seleção múltipla | Importar / Exportar |
|---|---|---|
| ![Adicionar meme](screenshots/add_meme.png) | ![Seleção múltipla](screenshots/add_meme_multi.png) | ![Importar/Exportar](screenshots/import_export.png) |

## Uso básico

1. **Adicionar**: toque no botão "Adicionar" (canto inferior direito) e selecione uma ou várias imagens da galeria. Dê uma legenda e algumas tags.
2. **Navegar**: o feed mostra tudo em grid. Toque num meme pra ver em tela cheia, favoritar, compartilhar ou editar.
3. **Filtrar**: toque em "Tags" (ícone de pasta) e escolha uma tag pra filtrar o feed. Toque de novo pra desmarcar.
4. **Buscar**: toque na lupa e digite uma legenda ou tag.
5. **Ordenar**: toque no ícone de ordenação e escolha: recentes, antigos, A→Z, ou **manual** (arrasta os memes com o dedo na ordem que quiser).
6. **Reordenar tags**: na tela de Tags, toque no ícone de arrastar e mova as tags na ordem que preferir.
7. **Exportar/Importar**: toque no ícone de setas na AppBar. Exporta um ZIP com tudo (imagens + metadados) e importa de volta em outro aparelho.

## Funcionalidades

- Feed em grid (2 colunas) com busca e filtro por tag
- Filtro "Recentes" (últimos 7 dias) com chip no feed
- Adicionar múltiplas imagens de uma vez (mesma legenda/tags)
- **Detalhe: zoom, favoritar, editar, excluir, compartilhar, copiar para clipboard**
- Tags com reordenação drag-and-drop (filtro multi-tag usa OR — mostra quem tem qualquer das tags)
- Ordenação: data (asc/desc), legenda A→Z, manual (arrastar memes)
- Tema claro/escuro
- **Exportar acervo**: ZIP com imagens, `memes.json` e `tag_order.json`
- **Importar acervo**: restaura memes, tags e ordem a partir do ZIP
- **Tags via metadados**: lê EXIF UserComment e XMP `dc:subject` automaticamente na importação
- **Import via ADB**: fallback para `/sdcard/gallery_import.json` em release builds
- **Lixeira (soft delete)**: excluir marca no DB — arquivo fica no celular, restaurável via "Desfazer" ou tela de lixeira
- **Duplicados**: detecção por MD5, manter 1 / lixeirar N
- **OCR local**: `google_mlkit_text_recognition` extrai texto, busca por OCR
- **Smart Folders**: pastas por tags (AND), atualizam automaticamente
- **Auto-classificação**: OCR + `reclassifyAll()` no init
- **Moldura vazia abre galeria**: toque na moldura "Escolha imagens" na tela de adicionar → abre galeria
- Persistência 100% local (JSON + imagem no app)

## Tech

- Flutter (Dart), MVVM com `ChangeNotifier`
- `image_picker` + `share_plus` + `archive` + `file_picker` + `google_mlkit_text_recognition` + `crypto` + `clipboard`
- `image` v4.3.0 (EXIF UserComment + decodificação)
- Storage: `path_provider` (JSON + imagens na pasta do app)
- compileSdk 36 (exigência do `file_picker`)

## Build

```bash
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk
export ANDROID_HOME=$HOME/android-sdk
export PATH=$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH

flutter build apk --release
# APK: build/app/outputs/flutter-apk/app-release.apk
```