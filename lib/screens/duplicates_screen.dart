import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/meme.dart';
import '../providers/meme_provider.dart';

/// Scans the collection for duplicate images (MD5) and lets the user
/// keep the original and trash the rest.
class DuplicatesScreen extends StatefulWidget {
  const DuplicatesScreen({super.key});

  @override
  State<DuplicatesScreen> createState() => _DuplicatesScreenState();
}

class _DuplicatesScreenState extends State<DuplicatesScreen> {
  List<DuplicateGroup>? _groups;
  bool _scanning = true;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _done = false;
    });
    final provider = context.read<MemeProvider>();
    final groups = await provider.findDuplicates();
    if (!mounted) return;
    setState(() {
      _groups = groups;
      _scanning = false;
    });
  }

  Future<void> _keepOnly(DuplicateGroup group) async {
    final provider = context.read<MemeProvider>();
    final original = group.original;
    for (final dupe in group.extras) {
      await provider.moveToTrash(dupe.id);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Mantido "${original.caption.isEmpty ? original.ocrText : original.caption}". '
            '${group.extras.length} duplicado(s) movidos para a lixeira.'),
      ),
    );
    setState(() {
      _groups?.removeWhere((g) => g.original.id == original.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Duplicados'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reescanear',
            onPressed: _scanning ? null : _scan,
          ),
        ],
      ),
      body: _scanning
          ? const Center(child: CircularProgressIndicator())
          : _groups == null || _groups!.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.content_cut,
                            size: 64, color: theme.disabledColor),
                        const SizedBox(height: 12),
                        Text(
                          _done ? 'Nenhum novo duplicado' : 'Nenhum duplicado',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Todos os seus memes são únicos. 🎉',
                          style:
                              theme.textTheme.bodySmall?.copyWith(
                                  color: theme.disabledColor),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _groups!.length,
                  itemBuilder: (c, i) {
                    final g = _groups![i];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.copy,
                                    size: 20, color: theme.disabledColor),
                                const SizedBox(width: 8),
                                Text(
                                  '${g.members.length} cópias idênticas',
                                  style: theme.textTheme.titleSmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Thumbnails grid (original first)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: g.members
                                  .map((m) => _ThumbCard(
                                        meme: m,
                                        isOriginal: m.id == g.original.id,
                                      ))
                                  .toList(),
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerRight,
                              child: FilledButton.icon(
                                onPressed: () => _keepOnly(g),
                                icon: const Icon(Icons.favorite),
                                label: Text(
                                    'Manter 1, lixeirar ${g.extras.length}'),
                              ),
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

class _ThumbCard extends StatelessWidget {
  final Meme meme;
  final bool isOriginal;
  const _ThumbCard({required this.meme, required this.isOriginal});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final file = File(context.read<MemeProvider>().displayPathFor(meme));
    return Column(
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                file,
                width: 72,
                height: 72,
                cacheWidth: 160,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 72,
                  height: 72,
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: const Icon(Icons.broken_image, size: 28),
                ),
              ),
            ),
            if (isOriginal)
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green.withAlpha(200),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'original',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          isOriginal ? 'manter' : 'duplicado',
          style: theme.textTheme.labelSmall
              ?.copyWith(color: theme.disabledColor),
        ),
      ],
    );
  }
}
