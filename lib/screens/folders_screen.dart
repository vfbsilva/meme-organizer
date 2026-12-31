import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/meme_provider.dart';
import '../models/smart_folder.dart';

/// Manage smart folders (saved tag filters that auto-update).
class FoldersScreen extends StatelessWidget {
  const FoldersScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final provider = context.read<MemeProvider>();
    final allTags = provider.allTags;
    final selected = <String>{};
    final nameCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDialog) => AlertDialog(
          title: const Text('Nova pasta'),
          content: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome da pasta',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Tags (meme precisa ter TODAS):'),
                ),
                const SizedBox(height: 4),
                if (allTags.isEmpty)
                  const Text('Nenhuma tag disponível ainda.',
                      style: TextStyle(color: Colors.grey))
                else
                  Flexible(
                    child: SizedBox(
                      height: 160,
                      child: ListView(
                        shrinkWrap: true,
                        children: allTags
                            .map((t) => CheckboxListTile(
                                  dense: true,
                                  title: Text(t),
                                  secondary: Text(
                                    '${provider.countMemesWithTag(t)}',
                                    style: const TextStyle(
                                        fontSize: 12),
                                  ),
                                  value: selected.contains(t),
                                  onChanged: (v) => setDialog(() {
                                    if (v == true) {
                                      selected.add(t);
                                    } else {
                                      selected.remove(t);
                                    }
                                  }),
                                ))
                            .toList(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isNotEmpty &&
                    selected.isNotEmpty) {
                  Navigator.pop(c, true);
                }
              },
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await provider.addSmartFolder(
        name: nameCtrl.text.trim(),
        tags: selected.toList(),
      );
    }
    nameCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctx = context;
    final provider = ctx.watch<MemeProvider>();
    final theme = Theme.of(ctx);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pastas'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Nova pasta',
            onPressed: () => _create(ctx),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(ctx),
        icon: const Icon(Icons.add),
        label: const Text('Nova pasta'),
      ),
      body: provider.smartFolders.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.folder_outlined,
                        size: 64, color: theme.disabledColor),
                    const SizedBox(height: 12),
                    Text('Nenhuma pasta criada',
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Pastas reúnem memes por tags e\natualizam sozinhas conforme você adiciona.\n\nToque em + para criar a primeira.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.disabledColor),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              itemCount: provider.smartFolders.length,
              itemBuilder: (c, i) {
                final f = provider.smartFolders[i];
                final count = provider.smartFolders
                        .where((x) => x.id == f.id)
                        .length ==
                    1
                    ? _countIn(provider, f)
                    : 0;
                final active = provider.activeFolderId == f.id;
                return Card(
                  margin: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  color: active
                      ? theme.colorScheme.primaryContainer
                      : null,
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(
                        active ? Icons.folder : Icons.folder_outlined,
                        color: active
                            ? theme.colorScheme.onPrimaryContainer
                            : theme.disabledColor,
                      ),
                    ),
                    title: Text(f.name),
                    subtitle: Text(
                      'Tags: ${f.tags.join(' + ')} · '
                      '$count meme(s)',
                    ),
                    onTap: () {
                      provider.openFolder(f.id);
                      if (provider.activeFolderId == f.id) {
                        Navigator.pop(context);
                      }
                    },
                    onLongPress: () async {
                      final action = await showDialog<String>(
                        context: c,
                        builder: (dc) => AlertDialog(
                          title: Text('Editar "$f.name"'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dc, 'rename'),
                              child: const Text('Renomear'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(dc, 'delete'),
                              child: const Text(
                                'Excluir',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(dc, null),
                              child: const Text('Cancelar'),
                            ),
                          ],
                        ),
                      );
                      if (action == 'rename') {
                        final ctrl = TextEditingController(text: f.name);
                        final newName = await showDialog<String>(
                          context: c,
                          builder: (dc) => AlertDialog(
                            title: const Text('Renomear pasta'),
                            content: TextField(
                              controller: ctrl,
                              autofocus: true,
                              decoration: const InputDecoration(
                                  border: OutlineInputBorder()),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dc, null),
                                child: const Text('Cancelar'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.pop(dc, ctrl.text.trim()),
                                child: const Text('Salvar'),
                              ),
                            ],
                          ),
                        );
                        if (newName != null && newName.isNotEmpty) {
                          await provider.renameSmartFolder(f.id, newName);
                        }
                        ctrl.dispose();
                      } else if (action == 'delete') {
                        final ok = await showDialog<bool>(
                          context: c,
                          builder: (dc) => AlertDialog(
                            title: const Text('Excluir pasta?'),
                            content:
                                Text('A pasta "$f.name" será removida.\n'
                                    'Os memes não são apagados.'),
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
                        if (ok == true) {
                          await provider.deleteSmartFolder(f.id);
                        }
                      }
                    },
                    trailing: active
                        ? Icon(Icons.check_circle,
                            color: theme.colorScheme.primary)
                        : null,
                  ),
                );
              },
            ),
    );
  }

  int _countIn(MemeProvider provider, SmartFolder f) =>
      provider.memes
          .where((m) => !m.isTrashed && f.matches(memeTags: m.tags))
          .length;
}