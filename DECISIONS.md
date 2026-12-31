# Decisões e Log de Otimização — Meme Organizer

## 2026-12-31

### Problema: Fotos pessoais na galeria do app
- Usuário viu fotos pessoais (sobrinho, cachorro, etc.) no app de memes
- Causa: `addMemesBatch()` copiava arquivos para diretório interno do app com UUID, perdendo o path original
- Consequência: Não dava para identificar/remover fotos pessoais pelo path

### Decisão 1: Usar path original em vez de copiar arquivos
**Antes:**
```dart
final dest = File('${_dir.path}/$id.$extSafe');
final src = File(item.sourceImage);
if (src.existsSync()) {
  await src.copy(dest.path);
}
paths.add(dest.path); // path interno com UUID
```

**Depois:**
```dart
// Use the original path (don't copy the file)
final destPath = item.sourceImage;
paths.add(destPath); // path original /sdcard/Pictures/...
```

**Benefícios:**
- Não duplica arquivos no storage
- Permite identificar/remover por path (ex: MemeImport vs Memes)
- Mais leve e rápido
- Arquivos continuam no lugar original no celular

### Decisão 2: Adicionar auto-reimport no init
**Problema:** App não era debuggable, não dava para limpar banco via ADB
**Solução:** Adicionar lógica de auto-reimport no `init()`:
- Se `gallery_import.json` existe E `memes.json` está vazio → reimportar automaticamente
- Após importar, deletar o `gallery_import.json`
- Permite reimportação sem interação do usuário

### Decisão 3: Método `removePersonalPhotos()` no feed_screen
**Lógica de remoção (SOFT-DELETE — nunca apaga arquivo físico):**
1. Arquivos em `/MemeImport/` com prefixo `FB_IMG`/`IMG-`/`IMG_`
2. Arquivos em `/Memes/` com prefixo `memeimport_`

**Métodos adicionados ao provider:**
- `removeWhere(bool Function(Meme) test)` — remove memes por predicate
- `persist()` — persiste estado atual
- `removeByBasenames(List<String> basenames)` — remove por lista de nomes

### Decisão 4: Segurança — NUNCA apagar/mover arquivos do celular
**Regra HARD:**
- App só organiza (soft-delete no banco)
- NUNCA `renameSync`/`deleteSync`/`copySync`+`deleteSync` em arquivos de imagem
- Trash/lixeira = flag `deletedAt` no banco (soft-delete puro)
- Arquivos físicos continuam onde estão

### Otimizações pendentes
1. [ ] Verificar se há métodos duplicados no provider
2. [ ] Otimizar `_invalidateMemesCache()` — está sendo chamado muitas vezes
3. [ ] Adicionar batch updates para evitar múltiplos `notifyListeners()`
4. [ ] Verificar se `reclassifyAll()` no init está causando bottleneck
5. [ ] Testar se thumbnails estão sendo gerados corretamente com paths originais
6. [ ] Limpar arquivos órfãos em `/sdcard/Pictures/Memes/` (memeimport_*) se o usuário quiser

### Commits
- `ba8c546` — fix: deleteSelected also must not move image files
- (pending) — refactor: use original paths + auto-reimport + removePersonalPhotos

### Arquivos modificados
- `lib/providers/meme_provider.dart`
  - `addMemesBatch()`: não copia mais, usa path original
  - `init()`: auto-reimport se gallery_import.json existe
  - Adicionados: `removeWhere()`, `persist()`, `removeByBasenames()`
- `lib/screens/feed_screen.dart`
  - Adicionado menu item: "Remover fotos pessoais (MemeImport)"
  - Adicionado handler: `_removePersonalPhotos()`

### Decisão 5: Menu "Reimportar tudo (limpar + importar)"
**Problema:** Banco do app tinha paths antigos (UUIDs), não dava para remover fotos pessoais
**Problema extra:** `getApplicationDocumentsDirectory()` em Android = `/data/user/0/.../app_flutter` (privado, ADB não acessa) — JSON push para `/sdcard/Android/data/...` não era encontrado
**Solução:** `_reimportAll()` escaneia as pastas diretamente no celular:
1. Limpa TODO o banco (`clearAllMemes()`)
2. Lista `/sdcard/Pictures/MemeImport/` e `/sdcard/Pictures/Memes/` (pula `memeimport_*`)
3. Importa tudo com **paths originais** (sem copiar arquivos)

**Benefícios:**
- Sem depender de JSON no diretório privado do app
- Banco fica limpo e consistente
- Paths originais permitem identificar/remover por localização

### Imports adicionados ao feed_screen.dart
```dart
import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
```

### Status
- [x] Build concluído (87.3MB)
- [x] APK instalado no celular
- [x] JSON de importação enviado (159 arquivos)
- [x] "Limpar tudo" executado via ADB (banco limpo)
- [x] "Importar da galeria" executado via ADB (159 arquivos importados)
- [x] "Remover fotos pessoais" executado via ADB (33 removidas → 126 memes)
- [x] Arquivos verificados intactos no celular (61 MemeImport + 106 Memes)

### Decisão 6: Automação via ADB + uiautomator
**Problema:** Usuário foi dormir, precisava executar o processo sozinho
**Solução:** Usar ADB + uiautomator para simular cliques na UI Flutter:
1. `adb shell uiautomator dump` para obter a tree de elementos
2. `adb shell input tap X Y` para clicar em botões
3. `adb shell am force-stop` / `am start` para reiniciar app
4. `adb logcat -d` para verificar logs do app

**Limitações:**
- Flutter não expõe accessibility tree completo
- Menu items aparecem com content-desc vazias às vezes
- Necessário dump + grep para encontrar coordinates

### Decisão 7: Fluxo final de importação
**Problema:** `_reimportAll()` escaneando filesystem direto falhava (permissão)
**Solução:** Usar o fluxo existente:
1. `pm clear` (limpa banco)
2. `adb push gallery_import.json` para `/sdcard/Android/data/.../files/`
3. `pm grant` permissões
4. Clique em "Importar da galeria" (lê JSON via MethodChannel Kotlin)
5. Clique em "Remover fotos pessoais (MemeImport)"

**Benefícios:**
- Usa MethodChannel Kotlin que tem acesso ao filesystem
- JSON com tags pré-classificadas
- Sem necessidade de permissão READ_EXTERNAL_STORAGE direta

### Commits
- `ba8c546` — fix: deleteSelected also must not move image files
- `961285e` — refactor: use original paths + auto-reimport + removePersonalPhotos + reimportAll
- (pending) — simplify menu + ANR fix + yield to UI thread

### Decisão 8: Simplificar menu
**Problema:** Menu tinha muitas opções redundantes/erradas
**Solução:** Remover itens duplicados:
- Removido: "Remover só 'importados' (sem outras tags)" — redundante com "Reimportar tudo"
- Removido: "Reclassificar por tema (OCR)" — funcionalidade avançada, não no menu principal
- Reorganizado: Menu agora tem seções claras:
  1. **Organização:** Tags, Pastas, Duplicados, Lixeira
  2. **Importação:** Importar da galeria, Reimportar tudo
  3. **Limpeza:** Remover fotos pessoais, Limpar tudo
  4. **Avançado:** Importar/Exportar, Tema, Ajuda

### Decisão 9: ANR — Add yield to UI thread
**Problema:** ANR "Meme Organizer não está respondendo" durante reimportação
**Causa:** `listSync()` e `addMemesBatch()` bloqueiam a main thread
**Solução:** Adicionar `await Future.delayed()` para yield à UI thread:
- Antes de `clearAllMemes()`
- Antes de `listSync()` em cada pasta
- Show snackbar "Reimportando..." para feedback ao usuário

**Arquivos modificados:**
- `lib/screens/feed_screen.dart`
  - Menu simplificado (removidos "Remover importados" e "Reclassificar")
  - `_reimportAll()`: yield to UI thread + snackbar de progresso

### Status
- [x] Menu simplificado
- [x] ANR fix aplicado (yield to UI thread)
- [x] Testar reimportação sem ANR (logcat confirma: `imported=0 skipped=216`)
- [x] Testar menu simplificado visualmente (uiautomator confirma itens)
- [x] Commitar

### Decisão 10: Dialog de confirmação inline (banner) para reimport
**Problema:** `showDialog()` com `AlertDialog` não aparecia consistentemente na UI — o menu popup `showModalBottomSheet` interceptava o toque e dismissava o dialog antes de ele renderizar.
**Solução:** Confirmar o reimport com um banner inline no body do `FeedScreen` (widget condicional `if (_showReimportDialog)`), não com `showDialog()`. O menu popup seta `setState(() => _showReimportDialog = true)` e o banner aparece na parte superior do grid com botões "Cancelar" e "Confirmar".
**Arquivos modificados:**
- `lib/screens/feed_screen.dart`
  - `bool _showReimportDialog = false;` no `_FeedScreenState`
  - `case 'reimport_all'`: `setState(() => _showReimportDialog = true)`
  - Body: banner condicional com `Text`, `Divider`, botões "Cancelar"/"Confirmar"
  - `_reimportAll()`: removido `showDialog()`, agora executa diretamente
- Commit `0fa3e62`

### Decisão 11: gallery_import.json no device — 216 entradas
**Nota:** O `gallery_import.json` em `/sdcard/Android/data/com.vfbsilva.meme_organizer/files/` tem **216 entradas** (não 338 como estava no `/sdcard/`). Todos os 3 arquivos no device (root, Memes, Android/data) são idênticos (md5 `47acea08cc39b05ab6a5d54d8dd70b68`).
**Detalhe:** 166 das 216 entradas têm tag `memes,importados` (tag genérica, não específica por tema). As 50 restantes têm tags específicas (ex: `futebol,gremio,kimbong`, `política,cabelo,piada`).
**Impacto:** A reimportação funciona corretamente com 216 entradas. Se o usuário quiser 338, precisa gerar um novo `gallery_import.json` com as entradas adicionais.
