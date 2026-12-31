import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cross_file/cross_file.dart';
import 'package:share_plus/share_plus.dart' as share;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/meme.dart';
import '../providers/meme_provider.dart';
import 'add_meme_screen.dart';
import 'detail_screen.dart';
import 'help_screen.dart';
import 'import_export_screen.dart';
import 'tags_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _searchCtrl = TextEditingController();
  bool _showSearch = false;
  bool _showReimportDialog = false;
  bool _reorderMode = false;
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _promptBatchTag(
      BuildContext ctx, MemeProvider provider,
      {required String mode}) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dctx) => AlertDialog(
        title: Text(mode == 'add' ? 'Adicionar tag' : 'Remover tag'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nome da tag',
            hintText: 'ex: reddit, whatsapp, import',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dctx, true),
            child: Text(mode == 'add' ? 'Adicionar' : 'Remover'),
          ),
        ],
      ),
    );
    final tag = (ctrl.text).trim().toLowerCase();
    ctrl.dispose();
    if (ok == true && tag.isNotEmpty) {
      if (mode == 'add') {
        provider.addTagToSelected(tag);
      } else {
        provider.removeTagFromSelected(tag);
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              mode == 'add'
                  ? 'Tag "$tag" adicionada a ${provider.selectedCount} memes'
                  : 'Tag "$tag" removida'),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _openSearch() {
    setState(() => _showSearch = true);
  }

  Future<void> _importGallery() async {
    debugPrint('[import] _importGallery button pressed');
    final provider = context.read<MemeProvider>();
    final messenger = ScaffoldMessenger.of(context);
    messenger
        .showSnackBar(const SnackBar(content: Text('Importando da galeria…')));
    final result = await provider.importFromGallery();
    if (!context.mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text(result.imported == 0
          ? 'Nada para importar (arquivo de requisição ausente ou vazio).'
          : 'Importados ${result.imported}, pulados ${result.skipped}.'),
    ));
  }

  Future<void> _clearAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Limpar tudo?'),
        content: const Text(
            'Isso remove todos os memes do app mas NÃO apaga os arquivos do celular. '
            'Você pode re-importar depois.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Limpar'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    final provider = context.read<MemeProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await provider.clearAllMemes();
    messenger.showSnackBar(
        const SnackBar(content: Text('Galeria limpa. Re-importe quando quiser.')));
  }

  Future<void> _removeImportados() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover memes "importados"?'),
        content: const Text(
            'Isso remove do app os memes que têm APENAS a tag "importados" (sem outras tags). '
            'Os arquivos no celular NÃO serão apagados.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    final provider = context.read<MemeProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final removed = await provider.removeOnlyImportados();
    messenger.showSnackBar(
        SnackBar(content: Text('$removed memes removidos (arquivos mantidos no celular).')));
  }

  Future<void> _removeMissingFiles() async {
    final provider = context.read<MemeProvider>();
    final count = provider.missingFileCount;
    if (count == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhum arquivo ausente')),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Limpar arquivos ausentes?'),
        content: Text(
            '$count meme(s) apontam para arquivos que não existem mais no celular. '
            'Removê-los do app? Os arquivos (que já não existem) não serão afetados.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    final removed = await provider.removeMissingFiles();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$removed meme(s) removidos')),
      );
    }
  }

  Future<void> _removePersonalPhotos() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover fotos pessoais?'),
        content: const Text(
            'Isso remove do app as fotos pessoais (FB_IMG, IMG-WA, IMG_) '
            'da pasta MemeImport e os arquivos memeimport_* da pasta Memes. '
            'Os arquivos no celular NÃO serão apagados.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    final provider = context.read<MemeProvider>();
    final messenger = ScaffoldMessenger.of(context);
    // Remove memes that are personal photos:
    // 1. In MemeImport folder with FB_IMG/IMG- prefix
    // 2. In Memes folder with memeimport_ prefix
    final before = provider.memes.length;
    provider.removeWhere((m) {
      final name = m.imagePath.split('/').last;
      final inMemeImport = m.imagePath.contains('MemeImport') &&
          (name.startsWith('FB_IMG') || name.startsWith('IMG-') || name.startsWith('IMG_'));
      final inMemesWithPrefix = m.imagePath.contains('/Memes/') && name.startsWith('memeimport_');
      return inMemeImport || inMemesWithPrefix;
    });
    await provider.persist();
    final removed = before - provider.memes.length;
    messenger.showSnackBar(
        SnackBar(content: Text('$removed fotos pessoais removidas (arquivos mantidos no celular).')));
  }

  Future<void> _reimportAll() async {
    final provider = context.read<MemeProvider>();
    final messenger = ScaffoldMessenger.of(context);

    // Show progress
    messenger.showSnackBar(const SnackBar(content: Text('Reimportando...')));
    await Future.delayed(const Duration(milliseconds: 100));

    // 1. Clear all memes (DB only — files stay on the phone)
    await provider.clearAllMemes();

    // 2. Reimport via MethodChannel (uses READ_MEDIA_IMAGES permission)
    final result = await provider.importFromGallery();
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.imported > 0
              ? 'Reimportado: ${result.imported} arquivos'
              : 'Nenhum arquivo encontrado',
        ),
      ),
    );
  }

  Future<void> _reclassify() async {
    final provider = context.read<MemeProvider>();
    final messenger = ScaffoldMessenger.of(context);
    messenger
        .showSnackBar(const SnackBar(content: Text('Reclassificando por tema…')));
    final updated = await provider.reclassifyAll();
    if (!context.mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text(
          updated == 0
              ? 'Nada a reclassificar (tags já atualizadas).'
              : '$updated memes reclassificados.'),
    ));
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchCtrl.clear();
    context.read<MemeProvider>().setSearchQuery('');
    setState(() => _showSearch = false);
  }

  void _showSortMenu() {
    final provider = context.read<MemeProvider>();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Ordenar por',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            RadioListTile(
              title: const Text('Mais recentes primeiro'),
              secondary: const Icon(Icons.schedule),
              value: SortMode.dateDesc,
              groupValue: provider.sortMode,
              onChanged: (v) {
                provider.setSortMode(v!);
                setState(() => _reorderMode = false);
                Navigator.pop(ctx);
              },
            ),
            RadioListTile(
              title: const Text('Mais antigos primeiro'),
              secondary: const Icon(Icons.access_time),
              value: SortMode.dateAsc,
              groupValue: provider.sortMode,
              onChanged: (v) {
                provider.setSortMode(v!);
                setState(() => _reorderMode = false);
                Navigator.pop(ctx);
              },
            ),
            RadioListTile(
              title: const Text('Legenda A → Z'),
              secondary: const Icon(Icons.sort_by_alpha),
              value: SortMode.captionAZ,
              groupValue: provider.sortMode,
              onChanged: (v) {
                provider.setSortMode(v!);
                setState(() => _reorderMode = false);
                Navigator.pop(ctx);
              },
            ),
            RadioListTile(
              title: const Text('Manual (arrastar com o dedo)'),
              secondary: const Icon(Icons.drag_handle),
              value: SortMode.manual,
              groupValue: provider.sortMode,
              onChanged: (v) {
                provider.setSortMode(v!);
                Navigator.pop(ctx);
                setState(() => _reorderMode = true);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _exitReorder() {
    final provider = context.read<MemeProvider>();
    setState(() => _reorderMode = false);
    // Keep SortMode.manual — do NOT reset to dateDesc.
    provider.finishManualReorder();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ordem salva!')),
    );
  }

  void _showMemeActions(BuildContext context, Meme meme) {
    final provider = context.read<MemeProvider>();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                meme.caption.isNotEmpty ? meme.caption : 'Meme',
                style: const TextStyle(fontWeight: FontWeight.bold),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ListTile(
              leading: Icon(
                meme.favorite ? Icons.favorite : Icons.favorite_border,
                color: meme.favorite ? Colors.red : null,
              ),
              title: Text(meme.favorite ? 'Desfavoritar' : 'Favoritar'),
              onTap: () async {
                await provider.toggleFavorite(meme.id);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('Compartilhar'),
              onTap: () {
                Navigator.pop(ctx);
                _showShareSheet(context, meme);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Editar'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => DetailScreen(memeId: meme.id)),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Excluir', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(ctx);
                final deleted = await provider.moveToTrash(meme.id);
                if (deleted != null && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          deleted.caption.isNotEmpty ? 'Excluído: ${deleted.caption}' : 'Meme excluído'),
                      duration: const Duration(seconds: 5),
                      action: SnackBarAction(
                        label: 'Desfazer',
                        onPressed: () {
                          provider.restoreMeme(deleted);
                        },
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showShareSheet(BuildContext context, Meme meme) async {
    try {
      await share.Share.shareXFiles(
        [XFile(meme.imagePath)],
        text: meme.caption,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao compartilhar: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MemeProvider>();
    final memes = provider.filtered;
    final theme = Theme.of(context);
    final isManual = provider.sortMode == SortMode.manual && _reorderMode;

    return Scaffold(
      appBar: _showSearch
          ? AppBar(
              title: TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Buscar por legenda ou tag…',
                  border: InputBorder.none,
                ),
                onChanged: (v) {
                  _searchDebounce?.cancel();
                  _searchDebounce = Timer(
                    const Duration(milliseconds: 200),
                    () {
                      if (mounted) context.read<MemeProvider>().setSearchQuery(v);
                    },
                  );
                },
              ),
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _closeSearch,
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchDebounce?.cancel();
                    _searchCtrl.clear();
                    provider.setSearchQuery('');
                  },
                ),
              ],
            )
          : AppBar(
              title: isManual
                  ? const Text('Arraste para reordenar',
                      style: TextStyle(fontWeight: FontWeight.bold))
                  : provider.hasSelection
                      ? Text('Seleção: ${provider.selectedCount}')
                      : const Text('🗿 Meme Organizer',
                          style: TextStyle(fontWeight: FontWeight.bold)),
              leading: isManual
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Concluir reordenação',
                      onPressed: _exitReorder,
                    )
                  : null,
              actions: [
                if (!isManual)
                  IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: 'Buscar',
                    onPressed: _openSearch,
                  ),
                if (!isManual)
                  IconButton(
                    icon: const Icon(Icons.sort),
                    tooltip: 'Ordenar',
                    onPressed: _showSortMenu,
                  ),
                if (!isManual)
                  PopupMenuButton<String>(
                    tooltip: 'Mais opções',
                    onSelected: (value) {
                      switch (value) {
                        case 'tags':
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const TagsScreen()),
                          );
                        case 'folders':
                          Navigator.pushNamed(context, '/folders');
                        case 'duplicates':
                          Navigator.pushNamed(context, '/duplicates');
                        case 'trash':
                          Navigator.pushNamed(context, '/trash');
                        case 'import_gallery':
                          _importGallery();
                        case 'reimport_all':
                          setState(() => _showReimportDialog = true);
                        case 'remove_personal':
                          _removePersonalPhotos();
                        case 'remove_missing':
                          _removeMissingFiles();
                        case 'clear_all':
                          _clearAll();
                        case 'import_export':
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const ImportExportScreen()),
                          );
                        case 'theme':
                          provider.toggleThemeMode();
                        case 'help':
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const HelpScreen()),
                          );
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'tags',
                        child: Text('Tags'),
                      ),
                      const PopupMenuItem(
                        value: 'folders',
                        child: Text('Pastas'),
                      ),
                      const PopupMenuItem(
                        value: 'duplicates',
                        child: Text('Duplicados'),
                      ),
                      const PopupMenuItem(
                        value: 'trash',
                        child: Text('Lixeira'),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'import_gallery',
                        child: Text('Importar da galeria'),
                      ),
                      const PopupMenuItem(
                        value: 'reimport_all',
                        child: Text('Reimportar tudo (limpar + importar)'),
                      ),
                      const PopupMenuItem(
                        value: 'remove_personal',
                        child: Text('Remover fotos pessoais'),
                      ),
                      const PopupMenuItem(
                        value: 'remove_missing',
                        child: Text('Limpar arquivos ausentes'),
                      ),
                      const PopupMenuItem(
                        value: 'clear_all',
                        child: Text('Limpar tudo'),
                      ),
                      const PopupMenuItem(
                        value: 'import_export',
                        child: Text('Importar / Exportar'),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'theme',
                        child: Text(
                          'Tema: ${switch (provider.themeMode) {
                            ThemeMode.dark => 'Escuro',
                            ThemeMode.light => 'Claro',
                            _ => 'Auto',
                          }}',
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'help',
                        child: Text('Ajuda'),
                      ),
                    ],
                  ),
              ],
            ),
      body: Column(
        children: [
          if (_showReimportDialog) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Reimportar tudo?'),
                  const SizedBox(height: 8),
                  Text(
                    'Isso limpa TODO o banco de dados do app e reimporta '
                    'todos os arquivos listados em gallery_import.json. '
                    'Os arquivos no celular NÃO serão apagados ou movidos.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => setState(() => _showReimportDialog = false),
                        child: const Text('Cancelar'),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _showReimportDialog = false);
                          _reimportAll();
                        },
                        child: const Text(
                          'Confirmar',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (provider.hasSelection && !isManual)
            _buildSelectionBar(provider),
          if (!isManual) _buildTagStrip(provider),
          Expanded(
            child: memes.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sentiment_dissatisfied,
                            size: 64, color: Colors.grey),
                        const SizedBox(height: 16),
                        Text(
                          _showSearch || provider.searchQuery.isNotEmpty
                              ? 'Nenhum meme encontrado'
                              : 'Nenhum meme ainda',
                          style: theme.textTheme.titleMedium,
                        ),
                        if (_showSearch || provider.searchQuery.isNotEmpty)
                          Text(
                            'Tente outra busca',
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.grey),
                          ),
                      ],
                    ),
                  )
                : isManual
                    ? _buildReorderableList(memes, provider)
                    : GridView.builder(
                        padding: const EdgeInsets.all(8),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.75,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                        itemCount: memes.length,
                        itemBuilder: (context, i) =>
                            _MemeCard(meme: memes[i]),
                      ),
          ),
        ],
      ),
      floatingActionButton: (isManual || provider.hasSelection)
          ? null
          : FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddMemeScreen()),
        ),
        icon: const Icon(Icons.add_photo_alternate),
        label: const Text('Adicionar'),
      ),
    );
  }

  /// Selection action bar shown when one or more memes are selected
  Widget _buildSelectionBar(MemeProvider provider) {
    final colorScheme = Theme.of(context).colorScheme;
    final visible = provider.filtered;
    return Material(
      color: colorScheme.primaryContainer,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              // Select all / deselect all
              IconButton(
                icon: Icon(
                  provider.selectedCount >= visible.length
                      ? Icons.deselect
                      : Icons.select_all,
                  size: 20,
                ),
                tooltip: provider.selectedCount >= visible.length
                    ? 'Desmarcar todos'
                    : 'Selecionar todos',
                color: colorScheme.onPrimaryContainer,
                onPressed: () {
                  if (provider.selectedCount >= visible.length) {
                    provider.clearSelection();
                  } else {
                    provider.selectAllVisible(visible);
                  }
                },
              ),
              Expanded(
                child: Text(
                  '${provider.selectedCount} selecionado${provider.selectedCount == 1 ? '' : 's'}',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: colorScheme.onPrimaryContainer),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // Add tag
              IconButton(
                icon: const Icon(Icons.label_outline, size: 20),
                tooltip: 'Adicionar tag',
                color: colorScheme.onPrimaryContainer,
                onPressed: () =>
                    _promptBatchTag(context, provider, mode: 'add'),
              ),
              // Favorite
              IconButton(
                icon: const Icon(Icons.favorite_border, size: 20),
                tooltip: 'Favoritar',
                color: colorScheme.onPrimaryContainer,
                onPressed: () => provider.toggleFavoriteSelected(),
              ),
              // Delete (double confirmation)
              IconButton(
                icon:
                    const Icon(Icons.delete_outline, size: 20,
                        color: Colors.red),
                tooltip: 'Excluir',
                onPressed: () async {
                  final count = provider.selectedCount;
                  final confirm1 = await showDialog<bool>(
                    context: context,
                    builder: (dctx) => AlertDialog(
                      title: const Text('Excluir memes'),
                      content: Text(
                        count == 1
                            ? 'Excluir 1 meme selecionado?'
                            : 'Excluir $count memes selecionados?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dctx, false),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.red),
                          onPressed: () => Navigator.pop(dctx, true),
                          child: const Text('Excluir'),
                        ),
                      ],
                    ),
                  );
                  if (confirm1 != true) return;

                  final confirm2 = await showDialog<bool>(
                    context: context,
                    builder: (dctx) => AlertDialog(
                      title: const Text('Confirmar exclusão'),
                      content: Text(
                        'Tem certeza? Serão movidos ${count} meme(s)\n'
                        'para a lixeira (podem ser restaurados).',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dctx, false),
                          child: const Text('Voltar'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.red),
                          onPressed: () => Navigator.pop(dctx, true),
                          child: const Text('Mover para lixeira'),
                        ),
                      ],
                    ),
                  );
                  if (confirm2 != true) return;

                  final deleted = await provider.deleteSelected();
                  if (deleted.isNotEmpty && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            deleted.length == 1
                                ? '1 meme na lixeira'
                                : '${deleted.length} memes na lixeira'),
                        duration: const Duration(seconds: 5),
                        action: SnackBarAction(
                          label: 'Desfazer',
                          onPressed: () {
                            for (final m in deleted) {
                              provider.restoreMeme(m);
                            }
                          },
                        ),
                      ),
                    );
                  }
                },
              ),
              // Clear
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: 'Limpar seleção',
                color: colorScheme.onPrimaryContainer,
                onPressed: provider.clearSelection,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Single-column list with real drag-and-drop reorder behavior
  Widget _buildReorderableList(List<Meme> memes, MemeProvider provider) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.all(8),
      header: const SizedBox(height: 0),
      itemCount: memes.length,
      onReorder: (oldIndex, newIndex) {
        final targetIndex = (newIndex > oldIndex ? newIndex - 1 : newIndex)
            .clamp(0, memes.length - 1);
        if (targetIndex == oldIndex) return;
        provider.reorderMeme(memes[oldIndex].id, memes[targetIndex].id);
      },
      itemBuilder: (context, i) => _ReorderableTile(
        key: ValueKey(memes[i].id),
        meme: memes[i],
      ),
    );
  }

  /// Horizontal strip of tag/folder filter chips below the app bar.
  Widget _buildTagStrip(MemeProvider provider) {
    final hasContent =
        provider.allTags.isNotEmpty || provider.activeFolder != null;
    if (!hasContent) return const SizedBox.shrink();
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        children: [
          if (provider.activeFolder != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InputChip(
                avatar: const Icon(Icons.folder, size: 16),
                label: Text(provider.activeFolder!.name),
                onDeleted: () => provider.openFolder(null),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: const Text('Todas'),
              selected:
                  provider.activeTags.isEmpty && provider.activeFolder == null,
              onSelected: (_) {
                provider.clearTags();
                if (provider.activeFolder != null) {
                  provider.openFolder(null);
                }
              },
            ),
          ),
          if (provider.activeTags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                avatar: const Icon(Icons.clear_all, size: 16),
                label: const Text('Limpar'),
                onPressed: provider.clearTags,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterChip(
              avatar: const Icon(Icons.schedule, size: 16),
              label: const Text('Recentes'),
              selected: provider.recentOnly,
              onSelected: (_) => provider.toggleRecentOnly(),
              showCheckmark: false,
            ),
          ),
          ...provider.allTags.map(
            (t) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(
                label: Text('$t (${provider.countMemesWithTag(t)})'),
                selected: provider.isTagActive(t),
                onSelected: (_) => provider.toggleTag(t),
                showCheckmark: false,
              ),
            ),
          ),
          ActionChip(
            avatar: const Icon(Icons.tune, size: 16),
            label: const Text('Gerenciar'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TagsScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

/// Single tile in the manual reorder list — thumbnail + caption + drag handle
class _ReorderableTile extends StatelessWidget {
  final Meme meme;

  const _ReorderableTile({super.key, required this.meme});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final imagePath = context.read<MemeProvider>().displayPathFor(meme);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          // Drag handle
          Container(
            padding: const EdgeInsets.all(8),
            color: colorScheme.surfaceContainerHighest,
            child: Icon(Icons.drag_handle,
                size: 20, color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(width: 8),
          // Thumbnail
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 64,
              height: 64,
              child: Image.file(
                File(imagePath),
                cacheWidth: 128,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: colorScheme.surfaceContainerHighest,
                  child: Icon(Icons.broken_image,
                      size: 24, color: colorScheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Caption
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meme.caption.isNotEmpty ? meme.caption : '(sem legenda)',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                if (meme.favorite)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Icon(Icons.favorite,
                        size: 16, color: colorScheme.error),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemeCard extends StatelessWidget {
  final Meme meme;

  const _MemeCard({required this.meme});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final isSelected = context.select<MemeProvider, bool>((p) => p.isSelected(meme.id));
    final hasSelection = context.select<MemeProvider, bool>((p) => p.hasSelection);
    final shownTags = meme.tags.take(3).toList(growable: false);
    final activeTagMask = context.select<MemeProvider, int>((p) {
      var mask = 0;
      for (var i = 0; i < shownTags.length; i++) {
        if (p.isTagActive(shownTags[i])) mask |= 1 << i;
      }
      return mask;
    });
    final imagePath = context.select<MemeProvider, String>((p) => p.displayPathFor(meme));

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: isSelected ? 4 : 2,
      shape: isSelected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colorScheme.primary, width: 2),
            )
          : null,
      child: InkWell(
        onTap: () {
          final provider = context.read<MemeProvider>();
          if (hasSelection) {
            provider.toggleSelection(meme.id);
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => DetailScreen(memeId: meme.id)),
            );
          }
        },
        onLongPress: () {
          (context.findAncestorStateOfType<_FeedScreenState>())?._showMemeActions(
            context, meme);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(imagePath),
                    cacheWidth: 400,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: colorScheme.surfaceContainerHighest,
                      child: Icon(Icons.broken_image,
                          size: 48, color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                  if (meme.favorite)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(Icons.favorite,
                            color: Colors.red, size: 18),
                      ),
                    ),
                  // Selection checkbox — bottom right corner
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: GestureDetector(
                      onTap: () => context.read<MemeProvider>().toggleSelection(meme.id),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colorScheme.primary
                              : Colors.black38,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          isSelected
                              ? Icons.check
                              : Icons.add_circle_outline,
                          size: 18,
                          color: isSelected
                              ? colorScheme.onPrimary
                              : Colors.white70,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meme.caption.isNotEmpty)
                    Text(
                      meme.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  if (shownTags.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: List.generate(shownTags.length, (i) {
                          final t = shownTags[i];
                          final active = (activeTagMask & (1 << i)) != 0;
                          return InkWell(
                            onTap: () => context.read<MemeProvider>().toggleTag(t),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              margin: const EdgeInsets.only(right: 4),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: active
                                    ? colorScheme.primary
                                    : colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                t,
                                style: theme.textTheme.labelSmall?.copyWith(
                                    color: active
                                        ? colorScheme.onPrimary
                                        : colorScheme.onPrimaryContainer),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}