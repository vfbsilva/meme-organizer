# Decisões de Projeto — Meme Organizer

Registro das decisões técnicas tomadas durante o desenvolvimento.

## Arquitetura

| Decisão | Racional |
|---|---|
| **MVVM com `ChangeNotifier`** (sem bloc/cubit) | Simplicidade: o app é pequeno, um provider por domínio (`MemeProvider`) resolve. Evita dependências pesadas e boilerplate. |
| **State management: `provider`** | Nativo do Flutter, sem código gerado, fácil de testar. |
| **100% local, sem backend** | Sem conta, sem nuvem, sem internet. O usuário é dono dos dados. |
| **Storage: JSON + imagens na pasta do app** | Simples, legível, portável. `path_provider` resolve o caminho. |

## Modelos de Dados

| Decisão | Racional |
|---|---|
| **`Meme`**: id (uuid), imagePath, caption, tags[], createdAt, favorite, manualOrder | Cobrindo o mínimo para organização sem sobrecarregar. `manualOrder` permite reordenação manual. |
| **Tags são strings, não entidade separada** | Tags são livres (o usuário inventa), não precisam de CRUD próprio. Derivadas dos memes. |
| **`tag_order.json` separado de `memes.json`** | A ordem das tags é independente do conteúdo dos memes. Persistir junto misturaria responsabilidades. |
| **`manualOrder` no meme, não numa lista separada** | Mais simples: cada meme tem sua posição (ou null = ordenar por data). |

## Ordenação e Reordenação

| Decisão | Racional |
|---|---|
| **`enum SortMode { dateDesc, dateAsc, captionAZ, manual }`** | Cobrem os casos reais. `manual` é o diferencial. |
| **`ReorderableGridView` para memes** | Flutter nativo, sem package extra. O usuário arrasta os cards na ordem que quiser. |
| **`ReorderableListView.builder` para tags** | Mesma lógica, lista vertical. Ordem persistida em `tag_order.json`. |
| **`manualOrder` null = posição implícita** | Se o meme não tem `manualOrder`, ele é ordenado por data. Ao arrastar, recebe um índice. |

## Exportar / Importar

| Decisão | Racional |
|---|---|
| **ZIP com `images/` + `memes.json` + `tag_order.json`** | Formato universal, compacto, legível. O usuário pode inspecionar o JSON. |
| **`archive` 3.6.1 em Dart puro (`archive_io.dart`)** | Sem shell nativo. `ZipFileEncoder` dentro de `Isolate.run` evita carregar todo o acervo em RAM na UI thread. |
| **`imagePath` no export é relativo** (`images/<basename>`) | O ZIP é portável. No import, os caminhos são reescritos para o storage local do app. |
| **Export via `share_plus`** | O usuário escolhe onde salvar/enviar. Sem permissão de armazenamento. |
| **Import via `file_picker`** | Abre o file picker do sistema. Sem permissão de armazenamento. |
| **`file_picker` 8.3.7 exige compileSdk 36** | Dependência transitiva `flutter_plugin_android_lifecycle 2.0.35` foi compilada contra android-36. |
| **`init.gradle` forçando compileSdk=36 em todos os módulos** | O `app` já tinha compileSdk=36, mas as dependências de plugins (file_picker, lifecycle) precisavam do mesmo. O init script roda antes de todos os módulos. |

## UI / UX

| Decisão | Racional |
|---|---|
| **Grid 2 colunas** | Densidade boa pra memes (geralmente quadrados ou perto disso). |
| **Adicionar: FAB + tela dedicada** | Separa a ação principal (adicionar) da navegação. |
| **Seleção múltipla com mesma legenda/tags** | O caso mais comum: vários memes do mesmo assunto. Evita repetir campos. |
| **`+N` badge no thumbnail** | Indica quantas imagens estão agrupadas sem lotar a tela. |
| **Ícones na AppBar: sort, import/export, tags, help** | Acesso rápido às funções principais sem menu oculto. |
| **Tela de ajuda (`HelpScreen`)** | Explica as funcionalidades sem depender de onboarding forçado. |

## Segurança

| Decisão | Racional |
|---|---|
| **Sem dados de máquina no repo** | Nenhum path local, nome de máquina, IP interno, `local.properties`. |
| **`local.properties` no `.gitignore`** | Contém `sdk.dir` e `flutter.sdk` específicos da máquina. |
| **Sem analytics, sem telemetria** | O app é 100% offline. Não há motivo para coletar dados. |

## Build

| Decisão | Racional |
|---|---|
| **compileSdk = 36** (hard-coded) | Exigência do `file_picker 8.3.7` → `flutter_plugin_android_lifecycle 2.0.35`. |
| **`init.gradle` no `android/`** | Força compileSdk=36 em todos os módulos Android (app + plugins). Sem isso, o build falha com "compiled against SDK 36". |
| **Java 21 (OpenJDK)** | Versão mínima para o Gradle 9.x. |
| **Branch `main`, remote GitHub** | Simples. Sem proteção de branch (repo pessoal). |

## Dependências

| Package | Versão | Por quê |
|---|---|---|
| `provider` | ^6.1.2 | State management MVVM |
| `image_picker` | ^1.1.2 | Escolher fotos da galeria/câmera |
| `path_provider` | ^2.1.4 | Caminho do storage do app |
| `share_plus` | ^10.0.0 | Compartilhar memes e ZIPs |
| `uuid` | ^4.5.1 | IDs únicos para memes |
| `archive` | ^3.6.1 | ZIP em Dart puro (export/import) |
| `file_picker` | ^8.3.7 | Escolher ZIP para importar |
| `path` | ^1.9.0 | Manipulação de paths |

## Erros encontrados e como foram resolvidos

| Erro | Causa | Fix |
|---|---|---|
| `ZipFileEncoder` não encontrado em `archive.dart` | Exportado em `package:archive/archive_io.dart`, não em `archive.dart` | Importar `archive_io.dart` e usar `ZipFileEncoder` dentro de `Isolate.run` |
| `ArchiveFile.bytes()` não existe | API mudou | `ArchiveFile(name, size, bytes)` |
| `file.readBytesSync()` não existe | `ArchiveFile` não tem esse método | `file.content` (getter `dynamic`) → cast `List<int>` |
| `file_picker` exige compileSdk 36 | `flutter_plugin_android_lifecycle 2.0.35` compilado contra android-36 | `compileSdk = 36` + `init.gradle` |
| `process.run` no provider | Inválido no Android (sandbox) | `archive` em Dart puro |
| `Directory.createSync()` cria arquivo, não dir | Uso errado da API | `Directory(...).createSync(recursive: true)` |

## Otimizações e Correções

| Decisão | Racional |
|---|---|
| **Caches com dirty flag no `MemeProvider`** (`filtered`, `allTags`, `totalImageBytes`, `_existingThumbs`) | Evita refiltrar/reordenar e fazer `existsSync()`/`lengthSync()` a cada rebuild; `allTags` usa `Set` para `_tagOrder`. |
| **Helpers `hasThumb`, `displayPathFor`, `trashedImagePath`** | Centraliza resolução de caminho e elimina stat síncrono em `build()` (inclusive na lixeira, que move arquivos para `.trash/`). |
| **Thumbnails em `Isolate.run` + skip `.gif` + `encodePng` para PNG** | Remove decode/resize/encode da UI thread, evita reprocessar GIFs no startup e preserva transparência/codec em PNG. |
| **Limpeza de thumbnails órfãs** | Auto-purge no `init()`, `deletePermanently()` e `emptyTrash()` apagam também `thumbPath` e removem o ID de `_existingThumbs`. |
| **Operações em lote com 1 persist/notify** (`addMemesBatch`, `importFromGallery`, `deleteSelected`) | Evita serialização JSON repetida O(n²) com `flush: true` em imports e exclusões múltiplas. |
| **Instância única de `TextRecognizer` + fila sequencial** | Evita inicializar/fechar o modelo ML Kit por imagem e limita concorrência; fechamento protegido no `dispose()`. |
| **`_ocrThemes` como `static const` + comparação única de `Set`** | Elimina realocação do mapa de palavras-chave (e entrada `'gpu'` duplicada em `tech`) em `reclassifyAll`. |
| **Pré-filtro por tamanho + MD5 streaming em `Isolate.run`** | Em `findDuplicates` e `importFromGallery`, calcula hash via `md5.bind(openRead())` fora da UI thread apenas quando há colisão de tamanho. |
| **ZIP export/import em `Isolate.run` + `tag_order.json` unificado em JSON** | Usa `ZipFileEncoder` em disco, preserva extensão original no import (`$id$ext`) e unifica `tag_order.json` em JSON com fallback CSV legado. |
| **Escrita atômica (`.tmp` + `rename`) em `_persist()` e `persistTagOrder()`** | Previne corrupção de `memes.json` e `tag_order.json` em caso de interrupção/crash. |
| **Rebuilds granulares na UI** (`context.select` em `main.dart` e `_MemeCard`) | `MaterialApp` só reconstrói quando `themeMode` muda; `_MemeCard` usa bitmask `int` (`activeTagMask`) em vez de `Set.unmodifiable` por identidade. |
| **`cacheWidth` em `Image.file`, debounce (200 ms) na busca e cache de `visible`** | Reduz uso de RAM no decode (400/300/160/128 px), evita filtro a cada tecla e evita chamar `provider.filtered` múltiplas vezes em `_buildSelectionBar`. |
| **Correções de ciclo de vida e UI** | `dispose()` do `TransformationController` em `DetailScreen`; `watch` + `trashedImagePath` em `TrashScreen`; clamp em `onReorder` (`FeedScreen`) e `reorderTags` (`MemeProvider`). |
| **Higiene de dependências e R8 no release** | Removidos `intl` e `cupertino_icons`; `google_mlkit_commons: ^0.9.0` declarado explicitamente; `isMinifyEnabled = true`, `isShrinkResources = true` e `android/app/proguard-rules.pro`. |
