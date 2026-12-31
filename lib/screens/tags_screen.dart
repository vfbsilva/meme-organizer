import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/meme_provider.dart';

class TagsScreen extends StatefulWidget {
  const TagsScreen({super.key});
  @override
  State<TagsScreen> createState() => _TagsScreenState();
}

class _TagsScreenState extends State<TagsScreen> {
  bool _reorderMode = false;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MemeProvider>();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final allTags = provider.allTags;
    final query = _searchCtrl.text.trim().toLowerCase();
    final tags = query.isEmpty
        ? allTags
        : allTags.where((t) => t.toLowerCase().contains(query)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_reorderMode ? 'Reordenar tags' : 'Tags'),
        actions: [
          if (_reorderMode)
            IconButton(
              icon: const Icon(Icons.check),
              tooltip: 'Concluir reordenação',
              onPressed: () {
                setState(() => _reorderMode = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Ordem das tags salva')),
                );
              },
            )
          else ...[
            IconButton(
              icon: const Icon(Icons.drag_handle),
              tooltip: 'Reordenar tags',
              onPressed: () {
                provider.initReorderMode();
                setState(() => _reorderMode = true);
              },
            ),
            if (provider.activeTags.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.filter_alt_off),
                tooltip: 'Limpar filtro',
                onPressed: provider.clearTags,
              ),
          ],
        ],
      ),
      floatingActionButton: !(_reorderMode ||
              provider.activeTags.isEmpty ||
              query.isNotEmpty)
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                'Ver ${provider.filtered.length} meme${provider.filtered.length == 1 ? '' : 's'}',
              ),
            )
          : null,
      body: _reorderMode
          ? _buildReorderableList(allTags, theme, colorScheme, provider)
          : Column(
              children: [
                if (allTags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Buscar tag',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                Expanded(
                  child: allTags.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.label_outline,
                                  size: 64, color: Colors.grey),
                              const SizedBox(height: 16),
                              Text('Nenhuma tag ainda',
                                  style: theme.textTheme.titleMedium),
                              Text('Adicione tags aos seus memes',
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: Colors.grey)),
                            ],
                          ),
                        )
                      : tags.isEmpty
                          ? Center(
                              child: Text('Nenhuma tag encontrada',
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(color: Colors.grey)),
                            )
                          : _buildListView(
                              tags, theme, colorScheme, provider),
                ),
              ],
            ),
    );
  }

  Widget _buildReorderableList(
    List<String> tags,
    ThemeData theme,
    ColorScheme colorScheme,
    MemeProvider provider,
  ) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.all(8),
      buildDefaultDragHandles: true,
      itemCount: tags.length,
      onReorder: (oldIndex, newIndex) {
        provider.reorderTags(oldIndex, newIndex);
        provider.persistTagOrder();
      },
      itemBuilder: (context, i) {
        final tag = tags[i];
        final count = provider.countMemesWithTag(tag);
        return Card(
          key: ValueKey(tag),
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: const Icon(Icons.drag_handle, color: Colors.grey),
            title: Text(tag,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            trailing: Text('$count memes',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: Colors.grey)),
          ),
        );
      },
    );
  }

  Widget _buildListView(
    List<String> tags,
    ThemeData theme,
    ColorScheme colorScheme,
    MemeProvider provider,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: tags.length,
      itemBuilder: (context, i) {
        final tag = tags[i];
        final count = provider.countMemesWithTag(tag);
        final isActive = provider.isTagActive(tag);
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isActive
                  ? colorScheme.primary
                  : colorScheme.surfaceContainerHighest,
              child: Icon(
                isActive ? Icons.check : Icons.label_outline,
                color: isActive
                    ? colorScheme.onPrimary
                    : colorScheme.onSurface,
                size: 20,
              ),
            ),
            title: Text(tag,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(
                        fontWeight: isActive ? FontWeight.bold : null)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$count memes',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: Colors.grey)),
                const SizedBox(width: 4),
                if (isActive)
                  const Icon(Icons.check_circle,
                      size: 18, color: Colors.green)
                else
                  const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
            onTap: () {
              provider.toggleTag(tag);
            },
            onLongPress: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (dc) => AlertDialog(
                  title: Text('Excluir tag "$tag"?'),
                  content: Text(
                      'A tag será removida de todos os memes ('
                      '$count meme${count == 1 ? '' : 's'}).'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dc, false),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton(
                     
                      onPressed: () => Navigator.pop(dc, true),
                      child: const Text('Excluir'),
                    ),
                  ],
                ),
              );
              if (ok == true && mounted) {
                await provider.removeTagFromAll(tag);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Tag "$tag" removida de todos os memes')),
                );
              }
            },
          ),
        );
      },
    );
  }
}