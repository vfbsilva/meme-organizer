import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/meme_provider.dart';

/// Shows memes in the trash with restore / permanent-delete / empty.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctx = context;
    final provider = ctx.watch<MemeProvider>();
    final trashed = provider.trashed;
    final theme = Theme.of(ctx);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lixeira'),
        actions: [
          if (trashed.isNotEmpty)
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: ctx,
                  builder: (c) => AlertDialog(
                    title: const Text('Esvaziar lixeira?'),
                    content: const Text(
                      'Todos os memes serão deletados permanentemente. '
                      'Esta ação não pode ser desfeita.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Cancelar'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text(
                          'Esvaziar',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                );
                if (ok == true) await provider.emptyTrash();
              },
              child: const Text('Esvaziar'),
            ),
        ],
      ),
      body: trashed.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.delete_outline,
                        size: 64, color: theme.disabledColor),
                    const SizedBox(height: 12),
                    Text(
                      'Lixeira vazia',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Memes excluídos ficam aqui por 30 dias\nantes de serem apagados de vez.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.disabledColor),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              itemCount: trashed.length,
              itemBuilder: (c, i) {
                final m = trashed[i];
                final daysLeft = 30 -
                    (DateTime.now()
                            .difference(m.deletedAt ?? m.createdAt)
                            .inDays);
                return Card(
                  margin: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(provider.trashedImagePath(m)),
                        width: 56,
                        height: 56,
                        cacheWidth: 128,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image,
                          size: 28,
                        ),
                      ),
                    ),
                    title: Text(
                      m.caption.isEmpty
                          ? (m.ocrText.isNotEmpty
                              ? m.ocrText.substring(
                                  0,
                                  m.ocrText.length.clamp(0, 40))
                              : 'Sem título')
                          : m.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      'Na lixeira há ${_date(m.deletedAt)} · '
                      'auto-apaga em ${daysLeft.clamp(0, 30)}d',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.restore),
                          tooltip: 'Restaurar',
                          onPressed: () => provider.restoreMeme(m),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_forever,
                              color: Colors.red),
                          tooltip: 'Excluir de vez',
                          onPressed: () => provider.deletePermanently(m.id),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// Local helpers
String _date(DateTime? d) {
  if (d == null) return '—';
  return '${d.day}/${d.month}/${d.year}';
}
