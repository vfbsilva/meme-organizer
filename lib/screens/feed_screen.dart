import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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
  bool _reorderMode = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() => _showSearch = true);
  }

  void _closeSearch() {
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
              onTap: () {
                provider.toggleFavorite(meme.id);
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
              onTap: () {
                Navigator.pop(ctx);
                final deleted = provider.deleteMeme(meme.id);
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

  void _showShareSheet(BuildContext context, Meme meme) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Compartilhando: ${meme.imagePath}'),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildFilterChip() {
    final provider = context.watch<MemeProvider>();
    final tags = provider.activeTags;
    if (tags.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              'Filtrando: ${tags.join(', ')}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                    overflow: TextOverflow.ellipsis,
                  ),
              maxLines: 1,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            tooltip: 'Limpar filtro',
            visualDensity: VisualDensity.compact,
            onPressed: () => provider.clearTags(),
          ),
        ],
      ),
    );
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
                onChanged: (v) => provider.setSearchQuery(v),
              ),
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _closeSearch,
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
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
                if (provider.activeTags.isNotEmpty)
                  _buildFilterChip(),
                if (!isManual)
                  IconButton(
                    icon: const Icon(Icons.sort),
                    tooltip: 'Ordenar',
                    onPressed: () => _showSortMenu(),
                  ),
                if (!isManual)
                  IconButton(
                    icon: const Icon(Icons.swap_vert),
                    tooltip: 'Importar / Exportar',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ImportExportScreen()),
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.help_outline),
                  tooltip: 'Ajuda',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HelpScreen()),
                  ),
                ),
                if (!isManual)
                  IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: 'Buscar',
                    onPressed: _openSearch,
                  ),
                if (!isManual)
                  IconButton(
                    icon: const Icon(Icons.folder_outlined),
                    tooltip: 'Tags',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TagsScreen()),
                    ),
                  ),
                IconButton(
                  icon: Icon(
                    provider.themeMode == ThemeMode.dark
                        ? Icons.light_mode
                        : Icons.dark_mode,
                  ),
                  tooltip: 'Alternar tema',
                  onPressed: () => provider.toggleThemeMode(),
                ),
              ],
            ),
      body: memes.isEmpty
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
                  itemBuilder: (context, i) => _MemeCard(meme: memes[i]),
                ),
      floatingActionButton: isManual ? null : FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddMemeScreen()),
        ),
        icon: const Icon(Icons.add_photo_alternate),
        label: const Text('Adicionar'),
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
        provider.reorderMeme(memes[oldIndex].id, memes[newIndex].id);
      },
      itemBuilder: (context, i) => _ReorderableTile(
        key: ValueKey(memes[i].id),
        meme: memes[i],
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
    final thumbFile = File(meme.thumbPath);
    final imagePath = thumbFile.existsSync() ? meme.thumbPath : meme.imagePath;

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
    final provider = context.watch<MemeProvider>();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Use thumbnail if it exists, fall back to original image
    final thumbFile = File(meme.thumbPath);
    final imagePath =
        thumbFile.existsSync() ? meme.thumbPath : meme.imagePath;

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => DetailScreen(memeId: meme.id)),
          );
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
                  if (meme.tags.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: meme.tags.take(3).map((t) {
                          final active = provider.isTagActive(t);
                          return InkWell(
                            onTap: () => provider.toggleTag(t),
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
                        }).toList(),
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