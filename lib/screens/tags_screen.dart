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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MemeProvider>();
    final tags = provider.allTags;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
      body: tags.isEmpty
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
          : _reorderMode
              ? _buildReorderableList(tags, theme, colorScheme, provider)
              : _buildListView(tags, theme, colorScheme, provider),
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
        final count = provider.tagCount(tag);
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
        final count = provider.tagCount(tag);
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
          ),
        );
      },
    );
  }
}