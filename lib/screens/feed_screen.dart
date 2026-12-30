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
    provider.setSortMode(SortMode.dateDesc);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ordem salva!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MemeProvider>();
    final memes = provider.filtered;
    final theme = Theme.of(context);
    final isManual = provider.sortMode == SortMode.manual;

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
              ? _buildReorderableGrid(memes, provider)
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

  Widget _buildReorderableGrid(List<Meme> memes, MemeProvider provider) {
    return ReorderableGridView(
      padding: const EdgeInsets.all(8),
      crossAxisCount: 2,
      childAspectRatio: 0.75,
      crossAxisSpacing: 8,
      mainAxisSpacing:  8,
      itemCount: memes.length,
      onReorder: (oldIndex, newIndex) {
        provider.reorderMeme(memes[oldIndex].id, memes[newIndex].id);
      },
      itemBuilder: (context, i) => ReorderableItem(
        key: ValueKey(memes[i].id),
        child: _MemeCard(
          meme: memes[i],
          reorderable: true,
        ),
      ),
    );
  }
}

/// GridView com suporte a ReorderableDragStartListener
class ReorderableGridView extends StatelessWidget {
  final EdgeInsets padding;
  final int crossAxisCount;
  final double childAspectRatio;
  final double crossAxisSpacing;
  final double mainAxisSpacing;
  final int itemCount;
  final Function(int oldIndex, int newIndex) onReorder;
  final Widget Function(BuildContext, int) itemBuilder;

  const ReorderableGridView({
    required this.padding,
    required this.crossAxisCount,
    required this.childAspectRatio,
    required this.crossAxisSpacing,
    required this.mainAxisSpacing,
    required this.itemCount,
    required this.onReorder,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: padding,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: childAspectRatio,
        crossAxisSpacing: crossAxisSpacing,
        mainAxisSpacing: mainAxisSpacing,
      ),
      itemCount: itemCount,
      itemBuilder: (context, i) => ReorderableDragStartListener(
        index: i,
        child: itemBuilder(context, i),
      ),
    );
  }
}

/// Wrapper para permitir arrastar em grid
class ReorderableItem extends StatelessWidget {
  final Widget child;

  const ReorderableItem({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return child;
  }
}

class _MemeCard extends StatelessWidget {
  final Meme meme;
  final bool reorderable;

  const _MemeCard({required this.meme, this.reorderable = false});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MemeProvider>();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: reorderable ? 8 : 2,
      child: InkWell(
        onTap: () {
          if (reorderable) return;
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => DetailScreen(memeId: meme.id)),
          );
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(
                          File(meme.imagePath),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, _) => Container(
                            color: colorScheme.surfaceContainerHighest,
                            child: const Icon(Icons.broken_image, size: 48),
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
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 6),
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
                              children: meme.tags.take(2).map((t) {
                                return InkWell(
                                  onTap: () {
                                    final currentTag = provider.activeTag;
                                    provider.setActiveTag(
                                        currentTag == t ? null : t);
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 4),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: provider.activeTag == t
                                          ? colorScheme.primary
                                          : colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      t,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                              color: provider.activeTag == t
                                                  ? colorScheme.onPrimary
                                                  : colorScheme
                                                      .onPrimaryContainer),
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
            if (reorderable)
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.drag_handle,
                      color: Colors.white, size: 20),
                ),
              ),
          ],
        ),
      ),
    );
  }
}