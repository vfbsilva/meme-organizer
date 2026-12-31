import 'dart:io';
import 'package:clipboard/clipboard.dart';
import 'dart:typed_data';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart' as share;
import '../models/meme.dart';
import '../providers/meme_provider.dart';
import '../services/wallpaper_service.dart';

class DetailScreen extends StatefulWidget {
  final String memeId;
  const DetailScreen({super.key, required this.memeId});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  final _ctrl = TransformationController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MemeProvider>();
    final meme = provider.memes
        .where((m) => m.id == widget.memeId)
        .cast<Meme?>()
        .firstWhere((m) => m != null, orElse: () => null);

    if (meme == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Meme removido')),
        body: const Center(child: Text('Este meme não existe mais.')),
      );
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Copiar imagem para clipboard',
            onPressed: () async {
              final bytes = await File(meme.imagePath).readAsBytes();
              await ClipboardData.set(
                bytes: Uint8List.fromList(bytes),
                mimeType: _detectMimeType(meme.imagePath),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Imagem copiada para clipboard')),
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.wallpaper),
            tooltip: 'Usar como wallpaper',
            onPressed: () => _setWallpaper(context, meme),
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Compartilhar',
            onPressed: () => share.Share.shareXFiles(
              [XFile(meme.imagePath)],
              text: meme.caption,
            ),
          ),
          IconButton(
            icon: Icon(meme.favorite
                ? Icons.favorite
                : Icons.favorite_border),
            color: meme.favorite ? Colors.red : null,
            tooltip: 'Favoritar',
            onPressed: () => provider.toggleFavorite(meme.id),
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Editar',
            onPressed: () => _showEditDialog(context, provider, meme),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Excluir',
            onPressed: () => _delete(context, provider, meme),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              transformationController: _ctrl,
              minScale: 1.0,
              maxScale: 4.0,
              child: Center(
                child: Image.file(
                  File(meme.imagePath),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, _) => const Icon(
                    Icons.broken_image, size: 64),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            color: colorScheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (meme.caption.isNotEmpty) ...[
                  Text(meme.caption, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                ],
                if (meme.tags.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: meme.tags.map((t) {
                      return InputChip(
                        label: Text(t),
                        avatar: const Icon(Icons.label, size: 16),
                        backgroundColor:
                            provider.isTagActive(t) ? colorScheme.primary : null,
                        onDeleted: () => _confirmRemoveTagFromMeme(
                            context, provider, meme, t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  'Adicionado em ${meme.createdAt.toLocal()
                      .toString().split('.')[0]}',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(
      BuildContext context, MemeProvider provider, Meme meme) {
    final captionCtrl = TextEditingController(text: meme.caption);
    final tagsCtrl =
        TextEditingController(text: meme.tags.join(', '));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar meme'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: captionCtrl,
              decoration: const InputDecoration(labelText: 'Legenda'),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: tagsCtrl,
              decoration: const InputDecoration(
                labelText: 'Tags',
                helperText: 'Separe por vírgulas',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final tags = tagsCtrl.text
                  .split(',')
                  .map((t) => t.trim())
                  .where((t) => t.isNotEmpty)
                  .toList();
              provider.updateMeme(meme.id,
                  caption: captionCtrl.text, tags: tags);
              Navigator.pop(ctx);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  void _confirmRemoveTagFromMeme(
      BuildContext context, MemeProvider provider, Meme meme, String tag) {
    showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Remover tag'),
        content: Text('Remover a tag "$tag" deste meme?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              final newTags = List<String>.from(meme.tags)..remove(tag);
              provider.updateMeme(meme.id, tags: newTags);
              Navigator.pop(dctx, true);
            },
            child: const Text('Remover'),
          ),
        ],
      ),
    );
  }

  Future<void> _setWallpaper(BuildContext context, Meme meme) async {
    try {
      final result = await WallpaperService.setWallpaper(
        File(meme.imagePath),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao definir wallpaper: $e')),
        );
      }
    }
  }

  String _detectMimeType(String path) {
    final ext = path.toLowerCase().split('.').last;
    switch (ext) {
      case 'png': return 'image/png';
      case 'webp': return 'image/webp';
      case 'bmp': return 'image/bmp';
      case 'gif': return 'image/gif';
      default: return 'image/jpeg';
    }
  }

  Future<void> _delete(BuildContext context, MemeProvider provider, Meme meme) async {
    final deletedMeme = await provider.moveToTrash(meme.id);
    Navigator.pop(context);
    if (deletedMeme != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Meme na lixeira'),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => provider.restoreMeme(deletedMeme),
          ),
        ),
      );
    }
  }
}
