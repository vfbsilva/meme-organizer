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
| **`archive` 3.6.1 em Dart puro** | Sem shell nativo, sem `ZipFileEncoder` (API mudou). `ZipEncoder().encode(Archive)` → `List<int>?`. |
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
| `ZipFileEncoder` não existe na 3.6.1 | API antiga, removida | `ZipEncoder().encode(Archive)` → `List<int>?` |
| `ArchiveFile.bytes()` não existe | API mudou | `ArchiveFile(name, size, bytes)` |
| `file.readBytesSync()` não existe | `ArchiveFile` não tem esse método | `file.content` (getter `dynamic`) → cast `List<int>` |
| `file_picker` exige compileSdk 36 | `flutter_plugin_android_lifecycle 2.0.35` compilado contra android-36 | `compileSdk = 36` + `init.gradle` |
| `process.run` no provider | Inválido no Android (sandbox) | `archive` em Dart puro |
| `Directory.createSync()` cria arquivo, não dir | Uso errado da API | `Directory(...).createSync(recursive: true)` |
